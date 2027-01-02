extends Node

var apartment_id: String = WorldState.current_apartment_id
var interactables: Array = []
var _memory_seed: int = 0                 # the building this flat was entered in (note_for_map)
var selected_index: int = 0
var _node_pick := NodePick.new()       # which node [interact] answers (follows the player; a Tab / wheel / click choice is pinned until they walk on)
# BalconyPan backdrop mode: build THIS apartment (instead of the current one) as
# passive scenery — modules + balcony art, no player/door/loot/enemies. Set both
# BEFORE add_child(), like building_floors' setup_floor/passive.
var setup_apartment: String = ""
var passive: bool = false
# The x of each revealed balcony's centre in this room (read by scripts/enemy_plane.gd so enemies
# can step up onto it). Filled by _build_modules on live rooms AND the BalconyPan backdrop.
var balcony_centers: Array = []

# --- 3003 scripted tutorial (first run only) ------------------------------
# The neighbour encounter is a hand-paced state machine driven from _process:
# see the zombie → it lunges (pause → PUSH intro) → pause → find a weapon →
# three nodes reveal → scavenge under a slow approach → pause → attack (2-hit
# kill) → key drops → pause → heal prompt. Beats that pause the game are run
# through TutorialManager (dialogue + press-a-key resume). docs/TUTORIAL.md.
enum TutStep { INTRO, APPROACH, PUSH, WEAPON, SCAVENGE, COMBAT, PACK, HEAL, DONE, WAKE, KEY }
# Low on purpose. Budget across the tutorial: 6 → −2 (3003 zombie) → −2 (3004
# barricade, teaching that barricades drain durability too) → 2 left for the
# hallway choice, where forcing the 3004 lock (−1) OR fighting the corridor
# zombie (−2, breaks the club) is a real either/or.
const EnemyFeet = preload("res://scripts/enemy_feet.gd")
const TUT_CLUB_DURABILITY = 6
# The neighbour stands almost at the back wall; with the trigger at 200px the
# curiosity beat fires when the player is about a quarter into the final room.
const TUT_BODY_INSET = 130.0    # the neighbour's body lies this far in from the back wall (clear of the camera's edge + the HUD portrait)
const TUT_WAKE_RANGE = 135.0    # player gets this close to the body on the floor → the scripted wake-up scene
const TUT_SEE_RANGE = 200.0     # player gets this close → curiosity + turn + release
# The first lunge fires the instant she STARTS to bite: her own horizontal gap to the player is inside her own reach
# (`_attack_reach()`), plus this much slack. It used to be a separate 30 compared with the EUCLIDEAN distance between the two
# origins, which folds in their ~17 px height gap - so a player who simply stood still was out of the beat's range at the very
# moment she bit (34.5 > 30): she bit them to death and the shove lesson never came (found in round 49m by a test that stands
# still; it failed on the old code too). Reading the zombie's own reach also means a later retune of her range cannot strand it.
# The taught push (range 40) connects with margin.
const TUT_LUNGE_SLACK = 1.0
var tut_step: int = -1          # -1 = not the tutorial apartment
var tut_zombie: Node = null
var tut_nodes: Array = []       # the three hidden anchors (junk / health / club)
var tut_pack: Node = null       # the backpack lying in 3003 (packless rule only)
var tut_pack_intro_done: bool = false

# Every ART VARIANT of each room type (tools/art/<name>.py writes each scene + its art). A module
# picks one per (apartment, slot) — WorldState.module_variant_index — so the same room type never
# looks the same flat to flat; each variant carries its OWN nodes on its OWN furniture. The first
# entry is the base scene (MODULE_SCENES). Locked by apartment_window_test._test_module_variants.
const ROOM_GROWTH := preload("res://scripts/room_growth.gd")
const OPEN_FURNITURE := preload("res://scripts/open_furniture.gd")
const RESIDENT_NPC := preload("res://scripts/resident_npc.gd")
var resident: Node = null      # the survivor living here, if any (WorldState "RESIDENTS")

const MODULE_VARIANTS = {
	"bedroom": ["res://scenes/Room_Modules/bedroom.tscn", "res://scenes/Room_Modules/bedroom_b.tscn",
		"res://scenes/Room_Modules/bedroom_c.tscn", "res://scenes/Room_Modules/bedroom_d.tscn",
		"res://scenes/Room_Modules/bedroom_e.tscn"],
	"bathroom": ["res://scenes/Room_Modules/bathroom.tscn", "res://scenes/Room_Modules/bathroom_b.tscn",
		"res://scenes/Room_Modules/bathroom_c.tscn", "res://scenes/Room_Modules/bathroom_d.tscn",
		"res://scenes/Room_Modules/bathroom_e.tscn"],
	"study": ["res://scenes/Room_Modules/study.tscn", "res://scenes/Room_Modules/study_b.tscn",
		"res://scenes/Room_Modules/study_c.tscn", "res://scenes/Room_Modules/study_d.tscn",
		"res://scenes/Room_Modules/study_e.tscn"],
	"kitchen": ["res://scenes/Room_Modules/kitchen.tscn", "res://scenes/Room_Modules/kitchen_b.tscn",
		"res://scenes/Room_Modules/kitchen_c.tscn", "res://scenes/Room_Modules/kitchen_d.tscn",
		"res://scenes/Room_Modules/kitchen_e.tscn"],
	"living_room": ["res://scenes/Room_Modules/living_room.tscn", "res://scenes/Room_Modules/living_room_b.tscn",
		"res://scenes/Room_Modules/living_room_c.tscn", "res://scenes/Room_Modules/living_room_d.tscn",
		"res://scenes/Room_Modules/living_room_e.tscn"],
	"dining_room": ["res://scenes/Room_Modules/dining_room.tscn", "res://scenes/Room_Modules/dining_room_b.tscn",
		"res://scenes/Room_Modules/dining_room_c.tscn", "res://scenes/Room_Modules/dining_room_d.tscn",
		"res://scenes/Room_Modules/dining_room_e.tscn"],
}

const MODULE_SCENES = {
	"bedroom": "res://scenes/Room_Modules/bedroom.tscn",
	"bathroom": "res://scenes/Room_Modules/bathroom.tscn",
	"study": "res://scenes/Room_Modules/study.tscn",
	"kitchen": "res://scenes/Room_Modules/kitchen.tscn",
	"living_room": "res://scenes/Room_Modules/living_room.tscn",
	"dining_room": "res://scenes/Room_Modules/dining_room.tscn"
}

# Fixed first-run tutorial layouts. These use the REAL room modules (which
# carry the search anchors) with a deterministic room-type per slot, instead
# of the old Tutorial/ stub scenes (which had no anchors, so nothing could be
# searched — the tutorial's core loop was dead). 3003 is the scripted first
# apartment (living room / kitchen / bedroom); its three nodes and the paced
# neighbour encounter are set up in _setup_tutorial() / _tutorial_process().
const TUTORIAL_LAYOUTS = {
	"3002": ["living_room", "bedroom", "bathroom"],
	"3003": ["living_room", "kitchen", "bedroom"],
	"3004": ["study", "kitchen", "bathroom"],
	"3005": ["living_room", "dining_room", "kitchen"],
}

const ModuleGeo = preload("res://scripts/module_geo.gd")
const MODULE_WIDTH = ModuleGeo.WIDTH                  # (docs/MODULE_WIDTH.md: ModuleGeo is the one source)
const LEFT_WALL_X = ModuleGeo.LEFT_WALL_X
var _arrived_by_balcony: bool = false   # the player came down a balcony, not through the front door (set in _ready before spawn_source is cleared)
var _arrived_by_door: bool = false      # the player walked in through the front door (set in _ready before spawn_source is cleared)
const ARRIVAL_X_LEFT := 140.0           # where the player stands on arrival at the left-hand door (the right-hand one is `_arrival_x_right()`: it follows the flat's width)
const ARRIVAL_PLAYER_HALF := 13.0       # the player's capsule half-width
const ARRIVAL_MARGIN := 14.0            # + clear air between them and a body stepped off the arrival point
# Wall-window placement inside a module. Y sits the whole window ON THE WALLPAPER band of the
# module art (world 262 = module-local 38: pane + frame span local ~10..66, under the crown
# moulding at 0..5 and above the chair rail at 70). At the old 284 (local 60) the window ran down
# through the chair rail into the panelling and over the furniture set against the wall (owner
# round 9, the first real module art). It stays ABOVE every scavenge node. INSET is how far in
# from the module edge the left/right window slot sits.
const MODULE_WINDOW_Y := 262.0
const MODULE_WINDOW_INSET := ModuleGeo.WINDOW_INSET
const CLICK_RADIUS = 10.0
const UI_FONT = preload("res://assets/fonts/menu/Jersey10.ttf")
const BalconyGeo = preload("res://scripts/balcony_geo.gd")

# The apartment interior in world space (tilemap measured y 207..367 = 160px
# tall; x comes from the tilemap per scene). The camera is LOCKED to this band
# (StairPan.apply_floor_camera) so it stops at the walls/ceiling instead of
# drifting into the grey void beside or above the apartment — same treatment
# building_floors gives a corridor. The tight band zooms the view in to fill it.
const ROOM_BAND_TOP := 215.0   # 8px lower than the old 207: a thin ceiling slab + this flat's floor edge (room_shell)
const ROOM_BAND_H := 160.0
# HOW MANY ROOMS THIS FLAT HAS (owner round 49f: "I like the idea of two-room apartments mixed among the three-room seeds, so the building has more variety"): `WorldState.apartment_span`,
# 3 or 2, a pure function of the seed and the flat's number (set when its modules are built). A two-room flat is 640 px long, not 960: its right wall, its zombies' right limit, the arrival
# spot beside a right-hand door and the mirror point all follow the span. The tutorial's flats and every balcony flat stay three, and a two-room flat is never breached.
var _span := 3


func _right_x() -> float:
	return float(LEFT_WALL_X + _span * MODULE_WIDTH)             # 1073 for three rooms


## Where the ceiling is, and how far along it a thing may go either way: (y, from x, to x). enemy_zombie_rotten.gd runs along it.
func ceiling_span() -> Vector3:
	return Vector3(ROOM_BAND_TOP + 9.0, float(LEFT_WALL_X) + 45.0, _x_hi())


func _x_hi() -> float:
	return _right_x() - 43.0                                      # the dead's right limit (1030)


func _arrival_x_right() -> float:
	return _right_x() - 23.0                                      # where the player stands arriving by a right-hand door (1050)


## The flat's lengthwise mirror: x' = (left wall + right wall) - x. The tutorial's flats (always three rooms) lay their beats out for a left-hand door and mirror them for a right-hand one.
func _mirror_x(x: float) -> float:
	return float(LEFT_WALL_X) + _right_x() - x


## The middle of the flat (which half of it an x is in).
func _flat_mid() -> float:
	return (float(LEFT_WALL_X) + _right_x()) * 0.5


## An x authored for the old 320 px, three-room flat (113..1073), carried along the flat's length to today's module width. Positions measured from a WALL (a body's inset from the end, the
## backpack beside the door) are screen distances and are NOT scaled — only the ones laid out ALONG the flat.
func _along(x_320: float) -> float:
	return float(LEFT_WALL_X) + (x_320 - float(LEFT_WALL_X)) * float(MODULE_WIDTH) / 320.0


var wall_foot_left := 0.0    # where each end wall meets the floor at the lane (set by _fit_view_and_walls)
var wall_foot_right := 0.0
var _exit_door_x := 0.0      # the front door's face at its mid-depth (set by _fit_view_and_walls)
var _exit_outward := 0.0     # -1 = the door is at the left end, +1 = the right; 0 = no drawn door

# Interior fire (Hazard 3 inside apartments). apartment_fire.gd is a no-sim, procedurally
# placed fire keyed to WorldState.apartment_active_fire_stage(floor,apt): LIGHT near the
# entrance, BLAZE across the room, CHARRED = scorch + smoke (no fire). See docs.
const APARTMENT_FIRE := preload("res://scripts/apartment_fire.gd")
const FIRE_BASE_Y_ROOM := 356.0        # room floor line the interior fire rises from (feet ~321+)
var _apt_fire = null
var _apt_fire_was_burning: bool = false
var _burn_clock := BurnClock.new()

const ANCHOR_RANGES = {
	"bedroom": [2, 5],
	"bathroom": [2, 5],
	"kitchen": [2, 5],
	"dining_room": [2, 4],
	"living_room": [2, 5],
	"study": [2, 4]
}

func _ready() -> void:
	add_to_group("tutorial_guide")                 # the first run's instruction card asks this flat what to do now (tutorial_task)
	add_to_group(InteractArbiter.GROUP)            # a maintenance room's fuse box / workbench answer [interact] (interact_ready); a flat answers nothing here
	# PASSIVE BACKDROP MODE (BalconyPan): build another apartment's interior as
	# scenery — modules + balcony art only, no player/door/loot/enemies — so the
	# apartment below can be stacked under this one during the descent pan.
	# Mirrors building_floors' setup_floor/passive pattern.
	if setup_apartment != "":
		apartment_id = setup_apartment
	if passive:
		_build_modules(WorldState.get_entrance_side(apartment_id), false)
		# The scene's own Player carries the room Camera2D — kill the camera
		# FIRST or it hijacks the view the frame this backdrop enters the tree.
		var pcam = get_node_or_null("Player/Camera2D")
		if pcam != null:
			pcam.enabled = false
		for dead_name in ["Player", "Area2D", "LootUI"]:
			var n = get_node_or_null(dead_name)
			if n != null:
				n.queue_free()
		# Populate the backdrop with the SAME enemies/bodies the live apartment
		# below will show, so they're already there during the descent pan instead
		# of popping in on landing. Frozen (no AI) — the real scene, with identical
		# deterministic spawns, replaces this within ~2s.
		_populate_passive_backdrop()
		return

	# Live apartment / maintenance room: grade it by time of day (never the balcony
	# passive backdrop above, which shares the pan's single canvas modulate).
	WorldState.apply_time_tint(self)

	# MAINTENANCE ROOM (maintenance.tscn): a small SAFE room — NO enemies, no apartment
	# modules, just 2 scavenge anchors (toolbox/fuse-weighted) + a spot to rest. Reuses
	# this scene's Player / camera / exit-door and the scavenge interaction layer below.
	if _is_maintenance():
		_setup_maintenance()
		return

	WorldState.note_apartment_entered(apartment_id)             # the journal map shows the flats you have stood inside
	add_to_group("flat_memory")
	_memory_seed = WorldState.master_seed

	var door = $Area2D
	var player = $Player
	var entrance_side = WorldState.get_entrance_side(apartment_id)
	var left_wall = $LeftWall
	var right_wall = $RightWall

	if entrance_side == "left":
		left_wall.process_mode = Node.PROCESS_MODE_DISABLED
		right_wall.process_mode = Node.PROCESS_MODE_ALWAYS
	else:
		right_wall.process_mode = Node.PROCESS_MODE_DISABLED
		left_wall.process_mode = Node.PROCESS_MODE_ALWAYS

	_build_modules(entrance_side, true)

	if entrance_side == "left":
		door.position.x = 96
		player.position.x = 140
		player.get_node("AnimatedSprite2D").flip_h = false
	else:
		door.position.x = _right_x() - 1.0
		player.position.x = _arrival_x_right()
		player.get_node("AnimatedSprite2D").flip_h = true

	# Arrived by climbing DOWN a balcony (see player.begin_balcony_descent): land
	# OUT ON this apartment's balcony plane (not back on the corridor), so the
	# player can move along it, step back inside with S, or re-access it later.
	_arrived_by_balcony = WorldState.spawn_source == "balcony"
	_arrived_by_door = WorldState.spawn_source == "door"
	if WorldState.spawn_source == "balcony":
		var bslot = WorldState.balcony_slot_in_apartment(apartment_id)
		if bslot < 0:
			bslot = 0
		var bx = LEFT_WALL_X + bslot * MODULE_WIDTH + BalconyGeo.CENTER_DX
		player.position.x = bx
		player.get_node("AnimatedSprite2D").flip_h = false
		if player.has_method("arrive_on_balcony_plane"):
			player.arrive_on_balcony_plane(bx)
		# A hard/roped-slip landing replays the hurt pose (HP already spent).
		if WorldState.balcony_arrival_hurt and player.has_method("flash_hurt"):
			player.flash_hurt()
		WorldState.balcony_arrival_hurt = false
		WorldState.spawn_source = ""

	# The dead that were chasing the player through the door (WorldState "FLAT FOLLOWERS"): taken by EVERY live room so the list can never
	# ride into a later one; only an ordinary flat plans them (below) - any other room just forgets them, and nothing was changed at the door.
	var incoming_followers: Array = WorldState.take_flat_followers()
	if _latch_cue_due():
		get_tree().create_timer(LATCH_CUE_DELAY).timeout.connect(_door_latch_cue)       # (fire-and-forget: CLAUDE.md robustness rule 8)

	# Spawn enemies — breached rooms use separate system with Big Zombie boss
	var door_state = WorldState.get_door_state(apartment_id)
	var breach_fire := WorldState.apartment_fire_stage(_apt_floor(), _apt_index())
	if door_state == WorldState.DoorState.BREACHED and breach_fire in [WorldState.FIRE_CHARRED, WorldState.FIRE_BLAZE]:
		# A breached apartment that BURNED: its pack burned with it (the fire rules below apply
		# to breached rooms too — a charred ruin used to still hold a live boss + pack).
		_burnt_breach(breach_fire)
	elif door_state == WorldState.DoorState.BREACHED and QuestBreach.holds(apartment_id):
		# Quest 006 (scripts/quest_breach.gd): a neighbour cornered at the far end and the things making their way there.
		quest_people = QuestBreach.populate(self, apartment_id, entrance_side, false)
		_begin_breach_music()
	elif door_state == WorldState.DoorState.BREACHED:
		_lay_breach_body()
		_spawn_breached_enemies()
		_begin_breach_music()
	elif WorldState.is_first_run and apartment_id == "3003":
		# The scripted first encounter: one zombie at the BACK of 3003 (the
		# GDD's weaponless first fight). Other tutorial apartments stay empty so
		# the player can learn to search in peace.
		tut_zombie = _spawn_tutorial_zombie(entrance_side)
		_spawn_tutorial_backpack(entrance_side)
	elif not (WorldState.is_first_run and WorldState.current_floor == 30):
		# Fire changes who's here (derived stage — a doused room's occupants still died in
		# the blaze that killed them): CHARRED = a dead ruin, no enemies; BLAZE = everyone
		# burned, so a couple of smouldering corpses instead of live enemies; LIGHT/none =
		# normal live spawn (they'll catch fire if they wander into the interior flames).
		var afs := WorldState.apartment_fire_stage(_apt_floor(), _apt_index())
		if afs == WorldState.FIRE_CHARRED:
			pass   # burnt-out ruin — no enemies
		elif afs == WorldState.FIRE_BLAZE:
			_spawn_burnt_corpses(1 + (hash(apartment_id) % 2))   # 1-2 burned corpses
		elif Quests.is_quest_flat(apartment_id):
			# A quest's flat (scripts/quests.gd): its own people, dead and drops — run by the outcome, not by the ordinary roll.
			quest_people = Quests.populate_flat(self, apartment_id, entrance_side)
		elif not WorldState.resident_for(apartment_id).is_empty():
			# Someone has held this flat behind its lock (resident_npc.gd) — no dead in here with them.
			resident = RESIDENT_NPC.spawn(self, apartment_id, WorldState.resident_for(apartment_id), entrance_side)
		elif _rescue_flat_open():
			pass     # someone in here is shouting for help — the three dead walking at them are laid in _spawn_hider, and no others
		elif WorldState.haven_flat(apartment_id):
			pass     # someone you saved in an earlier run lives here: a safe room — no dead, no riser (WorldState.havens)
		else:
			var zombie_count = WorldState.get_apartment_zombie_count(apartment_id)
			if zombie_count > 0:
				var apt_rng = RandomNumberGenerator.new()
				apt_rng.seed = hash(str(WorldState.master_seed) + "aptpos" + apartment_id)
				var zombie_scene = preload("res://scenes/enemy_zombie_standard.tscn")
				var positions = WorldState.get_zombie_positions(zombie_count, apt_rng, 150.0, _x_hi(), 321.0)
				var on_balcony := WorldState.balcony_spawn_pick(apartment_id, positions.size())
				var dressed := _dress_flat(positions, on_balcony)
				for pi in range(positions.size()):
					var pos: Vector2 = positions[pi]
					var key = str(WorldState.current_floor) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
					if WorldState.killed_zombies.has(key):
						continue
					if dressed.has(pi):                       # the plants or the rot have taken this one (scripts/enemy_variants.gd); the KEY keeps the seeded x
						pos.x = dressed[pi]["x"]
					var zombie = (dressed[pi]["scene"] if dressed.has(pi) else zombie_scene).instantiate()
					zombie.global_position = pos if _arrived_by_balcony else Vector2(_arrival_clear_x(zombie, pos.x, entrance_side == "left"), pos.y)
					zombie.spawn_key = key
					add_child(zombie)
					# Living-enemy memory: position + facing + health + alert + which plane (was
					# position only). See WorldState.apply_saved_zombie.
					if not WorldState.apply_saved_zombie(zombie) and pi == on_balcony:
						_seed_on_balcony(zombie)
			_spawn_riser(false)
			_plan_flat_followers(incoming_followers)
		if afs != WorldState.FIRE_CHARRED and afs != WorldState.FIRE_BLAZE:
			_spawn_revenant()
		# Someone hiding in a flat you can walk into (docs/NPC_AI.md) — the dead are about, so they hide.
		_spawn_hider(entrance_side)

	# Interior fire (after enemies, so burning enemies can already be in the room).
	_spawn_apartment_fire()

	# Charred ruin: the player says so, once per burnt flat per run — the fire got here first, so what's left is
	# scrap (not a broken room). Owner round 34.
	if WorldState.is_apartment_charred(_apt_floor(), _apt_index()) and WorldState.take_charred_intro(apartment_id):
		HUD.show_dialogue(WorldState.charred_intro_line(apartment_id), "", false, 5.0)

	var arrived_by_door: bool = WorldState.saved_player_x == 0.0 and not _arrived_by_balcony
	if arrived_by_door:
		_keep_arrival_clear(player, entrance_side)

	if WorldState.saved_player_x != 0.0:
		player.global_position = Vector2(WorldState.saved_player_x, WorldState.saved_player_y)
		WorldState.saved_player_x = 0.0
		WorldState.saved_player_y = 0.0
		# Loaded a save taken while OUT on a balcony plane: re-establish that plane
		# (held Y line + depth scale) so the player doesn't drift onto the default
		# line. bx mirrors the balcony-arrival branch above.
		if WorldState.saved_on_balcony_plane and player.has_method("restore_balcony_plane"):
			var rslot = WorldState.balcony_slot_in_apartment(apartment_id)
			if rslot < 0:
				rslot = 0
			player.restore_balcony_plane(LEFT_WALL_X + rslot * MODULE_WIDTH + BalconyGeo.CENTER_DX)
		WorldState.saved_on_balcony_plane = false
	QuestWalk.enter_flat(self, apartment_id, player)          # (quest 007: somebody who walks with you)

	_after_modules_ready()
	_frame_camera(player)


## Nothing solid may stand on the arrival point. A breach pack's positions run from x 150 (left) to 1030 (right), a remembered body
## may be standing at the door where the player fled it, and the player arrives at 140 / 1050 — so a body could overlap the arrival.
## A WIDE crawler (80 px) overlapping it shoved the player ~43 px on the first physics step, straight into the exit trigger, which
## walked them back out of the front door the instant they came in: the flat could not be entered (the descent bot met it in ~1 of 30
## characters; probe: 2 of 1740 builds). The cause is a GHOST: a body moved after it entered the tree is still where it was
## SPAWNED in the physics server until the first step (kinematic bodies take a new transform only then), and the player's first
## move_and_slide runs before that step — so the body must be spawned clear (`_arrival_clear_x` on the position BEFORE add_child), and
## one remembered somewhere on the spot is stepped off it afterwards (`_keep_arrival_clear`). Spawn keys (the kill / memory
## identity) are untouched. A door arrival only: a balcony landing or a loaded position is somewhere else.
func _arrival_clear_x(z: Node, x: float, left: bool) -> float:
	var half := 10.0
	var cs = z.get_node_or_null("CollisionShape2D")
	if cs != null and cs.shape != null:
		if cs.shape is RectangleShape2D:
			half = cs.shape.size.x * 0.5
		elif cs.shape is CapsuleShape2D or cs.shape is CircleShape2D:
			half = cs.shape.radius
	var need: float = half + ARRIVAL_PLAYER_HALF + ARRIVAL_MARGIN
	var ax: float = ARRIVAL_X_LEFT if left else _arrival_x_right()
	if absf(x - ax) < need:
		return ax + (need if left else -need)
	return x


func _keep_arrival_clear(player: Node, entrance_side: String) -> void:
	var left := entrance_side == "left"
	for z in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(z) or not (z is CharacterBody2D) or not is_ancestor_of(z):
			continue
		# (a nest crawler clinging to the wall has no collision YET — it drops the moment you walk in and lands solid where it hung)
		var clinging: bool = str(z.get("wall_mode")) in ["wall", "ceiling"]
		if z.get("is_dead") == true or (z.collision_layer & 1 == 0 and not clinging):
			continue                      # a corpse, a body lying still: nothing solid to push on
		var to_x: float = _arrival_clear_x(z, z.global_position.x, left)
		if to_x != z.global_position.x:
			if clinging:
				z.set("_wall_home_x", to_x)          # where it creeps about / drops from
			z.global_position.x = to_x


func _frame_camera(player: Node) -> void:
	# Lock the view to the apartment's own bounds (see StairPan.apply_floor_camera,
	# shared with building_floors): horizontal extent from this scene's tilemap,
	# vertical to the measured interior band — so the camera never shows the grey
	# beyond the walls or above the ceiling, and zooms in to fill the apartment.
	if player == null:
		return
	var cam = player.get_node_or_null("Camera2D")
	var tm = get_node_or_null("TileMapLayer")
	if cam == null or tm == null:
		return
	var b = StairPan.clean_bounds(tm)
	var band = Rect2(Vector2(b.position.x, ROOM_BAND_TOP), Vector2(b.size.x, ROOM_BAND_H))
	StairPan.apply_floor_camera(cam, band)
	if get_node_or_null("RoomShell") != null:
		_fit_view_and_walls(cam)


func _fit_view_and_walls(cam: Camera2D) -> void:
	# An apartment's end walls are drawn in perspective (module_walls / room_shell), so (1) the camera
	# reaches just far enough to show each end wall's face + a sliver of section, and (2) the solid
	# walls — and the exit trigger — move to where the drawn wall meets the floor at the walking lane,
	# so the player is stopped by the wall they SEE, not an invisible one short of it (owner round 9).
	# (3) The walls are drawn from where the camera stands when it is pinned at each end, whatever the camera does (round 52d: they used to follow it, and swung as the player neared an end).
	var vw: float = get_viewport().get_visible_rect().size.x
	if vw <= 1.0 or cam.zoom.x <= 0.0:
		return
	var half_view: float = vw / cam.zoom.x / 2.0
	var shell_script = load("res://scripts/room_shell.gd")
	var half_t: float = load("res://scripts/module_walls.gd").HALF_T
	var inner_l: float = float(LEFT_WALL_X) + half_t
	var inner_r: float = _right_x() - half_t
	var lim: Vector2 = shell_script.camera_limits_x(inner_l, inner_r, half_view)
	cam.limit_left = int(floor(lim.x))
	cam.limit_right = int(ceil(lim.y))
	wall_foot_left = shell_script.wall_foot_x(inner_l, float(cam.limit_left) + half_view)
	wall_foot_right = shell_script.wall_foot_x(inner_r, float(cam.limit_right) - half_view)
	_set_end_eyes(float(cam.limit_left) + half_view, float(cam.limit_right) - half_view)      # the end walls are drawn from where the camera stands pinned at each end
	_place_wall_inner_edge($LeftWall, wall_foot_left, true)
	_place_wall_inner_edge($RightWall, wall_foot_right, false)
	var door = get_node_or_null("Area2D")
	if door != null and not _is_maintenance():
		var left_entry := WorldState.get_entrance_side(apartment_id) == "left"
		door.position.x = wall_foot_left + 2.0 if left_entry else wall_foot_right - 2.0
		# Where the drawn front door is (module_walls._front_door), so the exit can walk THROUGH it.
		var cam_x: float = float(cam.limit_left) + half_view if left_entry else float(cam.limit_right) - half_view
		_exit_door_x = shell_script.door_face_x(inner_l if left_entry else inner_r, cam_x, exit_door_floor_y())
		_exit_outward = -1.0 if left_entry else 1.0


## Where the two end walls are drawn from: where the room camera stands when it is pinned at each end - FIXED (module_walls.end_eye), so an end wall never moves as the player nears it
## (owner round 52d: "the end wall moving as the player gets closer"). `_fit_view_and_walls` tells the walls and the shell the live numbers; `_set_default_end_eyes` the same numbers worked out
## from the screen the camera frames, for a room with no camera of its own (a passive backdrop) and until the live camera is framed.
func _set_end_eyes(eye_l: float, eye_r: float) -> void:
	var walls = get_node_or_null("ModuleWalls")
	if walls != null:
		walls.set_eyes(eye_l, eye_r)
	var shell = get_node_or_null("RoomShell")
	if shell != null:
		shell.set_eyes(eye_l, eye_r)


func _set_default_end_eyes() -> void:
	var half_view: float = _room_half_view()
	var half_t: float = load("res://scripts/module_walls.gd").HALF_T
	var lim: Vector2 = load("res://scripts/room_shell.gd").camera_limits_x(float(LEFT_WALL_X) + half_t, _right_x() - half_t, half_view)
	_set_end_eyes(lim.x + half_view, lim.y - half_view)


## Half the width (world px) the room camera shows - what `StairPan.apply_floor_camera` frames: the band ROOM_BAND_H tall fills the screen above the HUD bar (one formula, kept in step
## with it by flat_end_test).
func _room_half_view() -> float:
	var view := Vector2(1152.0, 648.0)
	var vr: Vector2 = get_viewport().get_visible_rect().size
	if vr.x > 1.0 and vr.y > 1.0:
		view = vr
	var zoom: float = maxf(view.y - StairPan.HUD_BAR_H, 1.0) / ROOM_BAND_H
	return view.x / zoom / 2.0


static func exit_door_floor_y() -> float:
	# The front door's mid-depth, from the geometry that draws it (module_walls: 338 .. 356 → 347).
	var mw = load("res://scripts/module_walls.gd")
	return (mw.DOOR_FLOOR + mw.ENTRANCE_FRONT) * 0.5


func exit_walk_points(player: Node2D) -> Array:
	# [threshold, beyond] for the player's walk out through the front door (door_open.gd): step up to
	# the door's mid-depth just inside its opening, then on through it. [] = no drawn door here.
	if _exit_outward == 0.0 or not is_instance_valid(player):
		return []
	var y: float = player.global_position.y + (exit_door_floor_y() - ROOM_FEET_Y)
	return [Vector2(_exit_door_x - _exit_outward * 3.0, y), Vector2(_exit_door_x + _exit_outward * EXIT_WALK_BEYOND, y)]


func _place_wall_inner_edge(wall: Node2D, inner_x: float, is_left: bool) -> void:
	# Move a wall body so its ROOM-side collision edge sits at inner_x.
	var col = wall.get_node_or_null("CollisionShape2D")
	if col == null or not (col.shape is RectangleShape2D):
		return
	var half_w: float = col.shape.size.x / 2.0
	var edge_off: float = col.position.x + (half_w if is_left else -half_w)
	wall.position.x = inner_x - edge_off


## What the journal's map will say of this flat: the places with something still to search, and what is moving in it. Asked for when the player leaves and whenever the journal opens.
func note_for_map() -> void:
	if passive or _is_maintenance() or not is_in_group("flat_memory") or _memory_seed != WorldState.master_seed:
		return                                                  # (a new game has begun behind it: this flat is not in its building)
	var places: Array = []
	for a in interactables:
		if is_instance_valid(a) and a.visible and not WorldState.is_anchor_searched(apartment_id, a.name):
			places.append(str(a.name))
	var dead := 0
	var ask: Array = [self]                                     # (walked, not asked of the tree: on the way out the children have left it already)
	while not ask.is_empty():
		var n: Node = ask.pop_back()
		ask.append_array(n.get_children())
		if n.is_in_group("zombie") and not (("is_dead" in n) and n.is_dead):
			dead += 1
	WorldState.note_flat(apartment_id, places, dead)


func _exit_tree() -> void:
	note_for_map()
	Game.music_release(self)
	# Don't leave the interior-fire haze lingering over the next scene. (Not a backdrop: freeing
	# the apartment below on stepping back in used to clear the LIVE room's haze.)
	if passive:
		return
	if HUD.has_method("set_smoke_fog"):
		HUD.set_smoke_fog(false)


func _apartment_fire_process(delta: float) -> void:
	# Interior fire, mirroring building_floors: standing in flame burns the player and any
	# enemies (they can walk into it and die), the HUD hazes while it burns/smoulders, and
	# fully dousing it records the apartment as OUT for this run (persists on re-entry).
	if passive:
		return   # a BalconyPan backdrop just RENDERS its fire; no damage/haze/douse
	if _apt_fire == null or not is_instance_valid(_apt_fire):
		return
	var player = get_node_or_null("Player")
	if player != null and player.has_method("receive_burn"):
		_burn_clock.tick(delta, _apt_fire.fire_hot_at(player.global_position.x), player)      # the corridor's rule (WorldState "FIRE DAMAGE")
	# Enemies catch fire in the room too (skip dead corpses so they never re-light). Only THIS
	# room's own: the fire test is x-only, and a BalconyPan backdrop (the apartment below) is in
	# the tree too — its frozen zombies were being burned to death by the fire a floor up.
	for z in get_tree().get_nodes_in_group("zombie"):
		if WorldState.owning_scene_root(z) != self:
			continue
		if ("is_dead" in z) and z.is_dead:
			if ("on_fire" in z) and z.on_fire:
				z.on_fire = false
			continue
		var inflame: bool = _apt_fire.fire_hot_at(z.global_position.x)
		if "on_fire" in z:
			z.on_fire = inflame
		if inflame and z.has_method("burn_tick"):
			z.burn_tick(delta)
	if HUD.has_method("set_smoke_fog"):
		var smoky: bool = _apt_fire.any_burning() or _apt_fire.has_smoulder()
		HUD.set_smoke_fog(smoky, clampf(_apt_fire.smoke_intensity(), 0.0, 1.0))
	# Fully put out (was burning, now not) → record this apartment doused for the run.
	if _apt_fire_was_burning and not _apt_fire.any_burning():
		_apt_fire_was_burning = false
		WorldState.mark_apartment_fire_out(_apt_floor(), _apt_index())
		HUD.show_feedback("The fire's out.")


func _is_maintenance() -> bool:
	# The scene's own source path — set whether it's the live current_scene or instantiated
	# in a test harness, so both take the maintenance branch.
	return scene_file_path.ends_with("maintenance.tscn")


# This room's OWN scene path (room.tscn / maintenance.tscn) — never get_tree().current_scene,
# which is the WRONG scene while a BalconyPan backdrop is built and null mid scene-change (the
# backdrop bug class — see CLAUDE.md). Falls back to the current scene only if this node wasn't
# instantiated from a file.
func _own_scene_path() -> String:
	if scene_file_path != "":
		return scene_file_path
	var cs = get_tree().current_scene
	return cs.scene_file_path if cs != null else ""


func _maintenance_key() -> String:
	# Per (floor, run) so its two anchors' searched/looted state persists on re-entry,
	# like an apartment's. Not a real apartment id (won't collide with "FF0A" ids).
	return "MAINT:" + str(WorldState.current_floor) + ":" + str(WorldState.current_run)


## 0.28 until 2026-12-22 (owner: "We can increase fuses by 3%" — now that one also floods a floor; not enough to make the lift an easy way down).
const MAINT_FUSE_SHARE := 0.31


func _maintenance_loot(rng: RandomNumberGenerator, floor_num: int = -1) -> String:
	# A maintenance room is where you find repair gear and spare parts: weighted
	# to Toolbox (019) and Fuse (020), with the odd bank-notes bundle; sometimes empty.
	# Owner 2026-11-04 ("drop the % of finding toolboxes by half"): the Toolbox share goes 0.36 -> 0.18; the Fuse, Scrap
	# and Notes shares are the widths they always were (MAINT_FUSE_SHARE / 0.16 / 0.10) and the room is emptier by what the toolbox gives up.
	# Round 49n: the toolbox share is a RAMP over the first descent floors (`WorldState.maintenance_toolbox_share`: 0.36 on floor 29 and above,
	# 0.18 from floor 25 down) - the first maintenance room is floor 27, so it sits at 0.27.
	var f: int = floor_num if floor_num >= 0 else WorldState.current_floor
	var t: float = WorldState.maintenance_toolbox_share(f)
	var fuses: float = MAINT_FUSE_SHARE + QuestLift.maintenance_extra(f)       # (quest 004: a few more near a man who needs them)
	var r := rng.randf()
	if r < t:
		return "019"   # Toolbox (two repairs at a workbench, `WorldState.TOOLBOX_CHARGES`)
	elif r < t + fuses:
		return "020"   # Fuse (powers the elevator)
	elif r < t + fuses + 0.16:
		return "037"   # Scrap Bag — spare parts, spendable at the workbench right here
	elif r < t + fuses + 0.26:
		return "033"   # Bank Notes
	return ""          # empty this time


func _setup_maintenance() -> void:
	var player = $Player
	# ONE-WAY entrance: always the LEFT doorway (the hole in the left brick wall). The left
	# wall is passable there; the right wall stays solid. Enter at the hole, walk right in;
	# walk back left through it to leave (the $Area2D exit trigger sits in the hole).
	$LeftWall.process_mode = Node.PROCESS_MODE_DISABLED
	$RightWall.process_mode = Node.PROCESS_MODE_ALWAYS
	$Area2D.position = Vector2(100, 300)
	apartment_id = _maintenance_key()
	player.position = Vector2(140, 321)                   # just inside the left doorway, clear of the workbench prompt
	player.get_node("AnimatedSprite2D").flip_h = false    # face right, into the room
	if WorldState.saved_player_x != 0.0:
		player.global_position = Vector2(WorldState.saved_player_x, WorldState.saved_player_y)
		WorldState.saved_player_x = 0.0
		WorldState.saved_player_y = 0.0
	# Set up the 2 scavenge anchors — toolbox/fuse-weighted loot, seeded + persistent.
	var interactable_script = load("res://scripts/interactable.gd")
	var mrng = RandomNumberGenerator.new()
	mrng.seed = hash(str(WorldState.master_seed) + "maint" + apartment_id)
	for child in get_children():
		if child is Marker2D and str(child.name).begins_with("anchor"):
			# Spread the two anchors to the ends of the room, clear of the centre
			# stations (workbench + fuse box) so their [E] never collides with a
			# station's [E]. Room spans x96..512; anchors sit on the floor (y315).
			if child.name == "anchor_maint_a":
				child.position = Vector2(408, 332)
			elif child.name == "anchor_maint_b":
				child.position = Vector2(472, 332)
			child.set_script(interactable_script)
			child.apartment_id = apartment_id
			child._ready()
			child.set_process(true)      # enable the glow/range _process (set_script alone won't)
			interactables.append(child)
			var passed = mrng.randf() <= 0.85   # most anchors have something here
			if not WorldState.is_anchor_searched(apartment_id, child.name):
				var item := _maintenance_loot(mrng)
				if passed and item != "":
					WorldState.set_anchor_item(apartment_id, child.name, item)
	_build_maintenance_props()
	_frame_camera(player)
	HUD.update_floor_label()


# Placeholder maintenance-room fixtures (coloured rects until the real art/UX lands).
# Room spans x96..512 (16px tiles); the player walks the floor at y~321. TWO stations,
# spaced apart so their [E] prompts never overlap:
#   - WORKBENCH  (floor, x235)  — the future weapon UPGRADE station (Scrap system).
#   - FUSE BOX   (wall,  x400)  — powers the ELEVATOR (fit 3 fuses).
# Each is accessed by standing IN FRONT of it (horizontal proximity), since a
# wall-mounted box sits above the player's feet and a feet-to-box distance check
# could never reach it.
# Interior is x112..500 with a brick-framed window filling x385..475 (right side);
# the walkable floor top is ~y352. Keep both stations on the CLEAR left-centre wall,
# well apart, and leave the floor in front of the window for the loot anchors.
const _WORKBENCH_X := 190.0
const _FLOOR_Y := 344.0               # where the bench, the crate and the chest stand: 9 px BEHIND the line people walk (353), as in a flat (round 87: they stood on the walker's own line, who seemed to float over them)
const _FUSE_BOX_X := 312.0
const _FUSE_BOX_Y := 282.0            # mid-wall, above the floor (reached horizontally)
const _SPRINKLER_X := 264.0           # the red sprinkler panel, between the bench and the lift's box (tools/art/sprinkler_panel.py)
const _STATION_REACH := 50.0          # how close (horizontally) the [E] prompt shows
var _fuse_box_pos: Vector2 = Vector2.ZERO
var _fuse_box_active: bool = false
var _workbench_pos: Vector2 = Vector2.ZERO
var _fuse_slots: Array = []           # the 3 flat slot rects, recoloured to show the fitted count (ONLY when the painted room / the fuse box's live layer is missing)
var _fuse_fx: Node2D = null           # the painted box's live layer: its fuses, pilot lamps and electricity (scripts/fuse_box_fx.gd)

const MAINTENANCE_ART := "res://assets/rooms/maintenance.png"   # tools/art/maintenance.py
const MAINTENANCE_WINDOW_ENERGY := 1.3        # a flat's own (apartment_window.gd): one window, and no lamp in here
const MAINTENANCE_META := "res://assets/rooms/maintenance.json"  # where its window's glass is
const MAINTENANCE_ART_POS := Vector2(97, 200)                     # the tilemap's used rect (416 x 176), 8 px up: see _FLOOR_Y
const FUSE_BOX_FX := preload("res://scripts/fuse_box_fx.gd")       # tools/art/fuse_box.py paints the cabinet + writes the numbers this reads


## The window's glass is a hole in the painted room (tools/art/maintenance.py writes where): the city stands behind it, seen through the wire and the cracks.
func _add_maintenance_view(art: Sprite2D) -> void:
	var meta = JSON.parse_string(FileAccess.get_file_as_string(MAINTENANCE_META)) if FileAccess.file_exists(MAINTENANCE_META) else null
	if not (meta is Dictionary) or not (meta.get("glass") is Array) or meta["glass"].size() < 4:
		return
	var g: Array = meta["glass"]
	var glass := Rect2(float(g[0]), float(g[1]), float(g[2]) - float(g[0]) + 1.0, float(g[3]) - float(g[1]) + 1.0)
	load("res://scripts/stair_window.gd").attach_glass(art, "maintenance", glass, WorldState.current_floor / 3 % 2)
	# …and lights the room the way a flat's window does: daylight / the sunset's pool / moonlight round the glass, a shaft slanting to the floor, and on the night run
	# the storm (its rain, and the lightning that flashes this light with the sky behind it).
	var at: Vector2 = art.position + glass.get_center()
	var light: PointLight2D = load("res://scripts/floor_lighting.gd").make_room_window_light(at, MAINTENANCE_WINDOW_ENERGY)
	light.name = "WindowLight"
	light.add_to_group("apt_window_light")
	light.set_meta("base_energy", light.energy)
	add_child(light)
	move_child(light, art.get_index() + 1)
	var beam: Node2D = load("res://scripts/window_beam.gd").new()
	beam.name = "WindowBeam"
	add_child(beam)
	move_child(beam, art.get_index() + 1)            # on the wall and the floor: under whoever stands in it
	beam.setup(at, 1.0, 1.0, true)
	if WorldState.current_run == 3:
		add_child(load("res://scripts/apartment_storm.gd").new())


func _build_maintenance_props() -> void:
	# The painted room (tools/art/maintenance.py): blockwork + pipes, a pegboard over the WORKBENCH,
	# the FUSE BOX (three empty porcelain holders), a wired-glass window onto the city, a drum, a crate
	# + tool chest under the loot nodes — right above the tilemap. The stations keep their
	# positions/reach; the box's fuses, pilot lamps and electricity are a live layer over the art
	# (scripts/fuse_box_fx.gd) so the 0-3 power state reads and a fuse pushed home crackles.
	if ResourceLoader.exists(MAINTENANCE_ART):
		var art := Sprite2D.new()
		art.name = "MaintenanceArt"
		art.texture = load(MAINTENANCE_ART)
		art.centered = false
		art.position = MAINTENANCE_ART_POS
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(art)
		var tm = get_node_or_null("TileMapLayer")
		if tm != null:
			move_child(art, tm.get_index() + 1)
			tm.visible = false                      # (only its collisions are wanted: the painted room is all there is to see)
		RoomDepth.add_to_maintenance(art)
		_add_maintenance_view(art)
		_workbench_pos = Vector2(_WORKBENCH_X, _FLOOR_Y)
		_fuse_box_pos = Vector2(_FUSE_BOX_X, _FUSE_BOX_Y)
		_add_sprinkler_panel()
		_add_fuse_fx()
		_fuse_box_active = true
		_refresh_fuse_slots(false)            # built, not changed: whatever is fitted shows settled, with no burst
		return
	# (fallback) placeholder fixtures.
	# Upgrade workbench — a wooden bench on the floor (the scrap upgrade station goes here).
	var bench := Polygon2D.new()
	bench.name = "Workbench"
	bench.polygon = PackedVector2Array([Vector2(-40, -30), Vector2(40, -30), Vector2(40, 0), Vector2(-40, 0)])
	bench.color = Color(0.44, 0.29, 0.17)
	bench.position = Vector2(_WORKBENCH_X, _FLOOR_Y)      # base sits ON the floor
	add_child(bench)
	var top := Polygon2D.new()   # a lighter benchtop lip
	top.polygon = PackedVector2Array([Vector2(-44, -34), Vector2(44, -34), Vector2(44, -28), Vector2(-44, -28)])
	top.color = Color(0.55, 0.38, 0.22)
	top.position = Vector2(_WORKBENCH_X, _FLOOR_Y)
	add_child(top)
	var vice := Polygon2D.new()  # a little grey vice/tool on the benchtop so it reads as a workstation
	vice.polygon = PackedVector2Array([Vector2(18, -46), Vector2(30, -46), Vector2(30, -34), Vector2(18, -34)])
	vice.color = Color(0.5, 0.52, 0.55)
	vice.position = Vector2(_WORKBENCH_X, _FLOOR_Y)
	add_child(vice)
	_workbench_pos = bench.position
	# Fuse box — a grey metal box mounted on the wall, with THREE fuse slots that light
	# up green as fuses are fitted (0/3 -> 3/3), so the power state reads at a glance.
	var fuse := Polygon2D.new()
	fuse.name = "FuseBox"
	fuse.polygon = PackedVector2Array([Vector2(-18, -24), Vector2(18, -24), Vector2(18, 24), Vector2(-18, 24)])
	fuse.color = Color(0.30, 0.33, 0.37)
	fuse.position = Vector2(_FUSE_BOX_X, _FUSE_BOX_Y)
	add_child(fuse)
	var rim := Polygon2D.new()   # a darker rim so the box has an edge
	rim.polygon = PackedVector2Array([Vector2(-18, -24), Vector2(18, -24), Vector2(18, -20), Vector2(-18, -20)])
	rim.color = Color(0.2, 0.22, 0.25)
	rim.position = Vector2(_FUSE_BOX_X, _FUSE_BOX_Y)
	add_child(rim)
	_add_fuse_slots()
	_fuse_box_pos = fuse.position
	_fuse_box_active = true
	_refresh_fuse_slots()


## The box's live layer, over the painted art (same local pixels). If its generated files are missing (never in a shipped build) the three flat slots stand in.
const SPRINKLER_ART := "res://assets/rooms/sprinkler_panel.png"
const SPRINKLER_SOUND := preload("res://assets/audio/fire/sprinkler_flood.wav")
const SPRINKLER_RUN := 6.0                # s the panel shows its fuse burning (the length of the sound)
var _sprinkler: Sprite2D = null
var _sprinkler_ui = null


func _add_sprinkler_panel() -> void:
	_sprinkler = Sprite2D.new()
	_sprinkler.name = "SprinklerPanel"
	_sprinkler.texture = load(SPRINKLER_ART)
	_sprinkler.hframes = 2
	_sprinkler.centered = false
	_sprinkler.position = Vector2(_SPRINKLER_X - 21.0, MAINTENANCE_ART_POS.y + 22.0)
	_sprinkler.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprinkler)
	var art = get_node_or_null("MaintenanceArt")
	if art != null:
		move_child(_sprinkler, art.get_index() + 1)


## The panel's map (scripts/sprinkler_ui.gd): which floor to flood for one fuse.
func open_sprinklers() -> void:
	if _sprinkler_ui == null or not is_instance_valid(_sprinkler_ui):
		_sprinkler_ui = preload("res://scripts/sprinkler_ui.gd").new()
		_sprinkler_ui.setup(WorldState.current_floor)
		_sprinkler_ui.flooded.connect(_on_flooded)
		add_child(_sprinkler_ui)
	HUD.hide_world_prompt(self)
	_sprinkler_ui.open()


## A floor has gone under. It happens out of sight: the fuse burns white in the panel, the pump winds up and the water goes away down the pipes.
func _on_flooded(floor_num: int) -> void:
	HUD.refresh_inventory()
	HUD.show_feedback("The pipes shudder. Floor %d is under water." % floor_num)
	var p := AudioStreamPlayer.new()
	p.stream = SPRINKLER_SOUND
	p.volume_db = -1.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	if _sprinkler != null:
		_sprinkler.frame = 1
		get_tree().create_timer(SPRINKLER_RUN).timeout.connect(_sprinkler_rest)


func _sprinkler_rest() -> void:
	if _sprinkler != null and is_instance_valid(_sprinkler):
		_sprinkler.frame = 0


func _add_fuse_fx() -> void:
	var fx: Node2D = FUSE_BOX_FX.new()
	fx.name = "FuseBoxFx"
	fx.position = MAINTENANCE_ART_POS
	add_child(fx)
	if fx.setup(hash(str(WorldState.master_seed) + "fusebox")):
		_fuse_fx = fx
		fx.powered_up.connect(_play_fuse_ding)       # the lift's bell, once the box has surged and settled
	else:
		fx.queue_free()
		_add_fuse_slots()


func _has_fuse_fx() -> bool:
	return _fuse_fx != null and is_instance_valid(_fuse_fx)


func _add_fuse_slots() -> void:
	# Three vertical fuse slots inside the box, recoloured by _refresh_fuse_slots (0-3 fitted).
	for i in range(3):
		var slot := Polygon2D.new()
		slot.polygon = PackedVector2Array([Vector2(-4, -13), Vector2(4, -13), Vector2(4, 13), Vector2(-4, 13)])
		slot.color = Color(0.12, 0.13, 0.15)                 # empty = dark
		slot.position = Vector2(_FUSE_BOX_X - 11 + i * 11, _FUSE_BOX_Y + 2)
		add_child(slot)
		_fuse_slots.append(slot)


var _workbench_ui = null


# The scrap upgrade station (docs/SCRAP_UPGRADES.md) — a pausing panel over the room.
func open_workbench() -> void:
	if _workbench_ui == null or not is_instance_valid(_workbench_ui):
		_workbench_ui = preload("res://scripts/workbench_ui.gd").new()
		add_child(_workbench_ui)
	HUD.hide_world_prompt(self)
	_workbench_ui.open()


## Show the box's state (0-3 fitted, powered or not). `animate`: play what changed (a fuse pushed home, the power coming on); false = it has just been built.
func _refresh_fuse_slots(animate: bool = false) -> void:
	if _has_fuse_fx():
		_fuse_fx.set_state(WorldState.elevator_fuses_loaded, WorldState.elevator_powered, animate)
		return
	# (placeholder) Recolour the three flat slots: fitted = amber (or green once powered), empty = dark.
	var lit := WorldState.elevator_fuses_loaded
	var on_col := Color(0.35, 0.85, 0.35) if WorldState.elevator_powered else Color(0.9, 0.72, 0.2)
	for i in range(_fuse_slots.size()):
		_fuse_slots[i].color = on_col if i < lit else Color(0.12, 0.13, 0.15)


func _fuse_box_prompt() -> String:
	# What [E] will do, given how many fuses are fitted and how many the player carries.
	if WorldState.elevator_powered:
		return "Lift powered  —  ride it from the corridor"
	var loaded := WorldState.elevator_fuses_loaded
	var need := WorldState.ELEVATOR_FUSES_NEEDED - loaded
	var carried := WorldState.fuse_count()
	if carried > 0:
		return "Fuse box (" + str(loaded) + "/3)  [{interact}] Fit fuse"
	return "Fuse box (" + str(loaded) + "/3)  —  need " + str(need) + " more fuse" + ("s" if need != 1 else "")


func _fit_fuses() -> void:
	if WorldState.elevator_powered:
		HUD.show_feedback("The lift's already powered — ride it from the corridor.")
		return
	var carried := WorldState.fuse_count()
	if carried <= 0:
		var need := WorldState.ELEVATOR_FUSES_NEEDED - WorldState.elevator_fuses_loaded
		HUD.show_feedback("The fuse box needs " + str(need) + " more fuse" + ("s" if need != 1 else "") + " to power the lift.")
		return
	var fitted := WorldState.fit_fuses_from_inventory()
	_refresh_fuse_slots(true)
	if WorldState.elevator_powered:
		# Power-on: the live box seats the fuses, surges and rings the lift's bell itself once it has settled (`powered_up`); the bare slots ding at once.
		if not _has_fuse_fx():
			_play_fuse_ding()
		HUD.show_feedback("The box hums to life — the lift is powered. Ride it from the corridor.")
	else:
		if not _has_fuse_fx():                  # (the live box thunks and zaps as each fuse seats)
			_play_fuse_click()
		var loaded := WorldState.elevator_fuses_loaded
		HUD.show_feedback("Fitted " + str(fitted) + " fuse" + ("s" if fitted != 1 else "") + " (" + str(loaded) + "/3).")


func _play_fuse_ding() -> void:
	var p := AudioStreamPlayer.new()
	p.stream = preload("res://assets/audio/elevator_ding.wav")
	p.volume_db = -4.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _play_fuse_click() -> void:
	# A softer, lower thunk for a partial fit (fuse seated, not yet powered).
	var p := AudioStreamPlayer.new()
	p.stream = preload("res://assets/audio/elevator_ding.wav")
	p.volume_db = -12.0
	p.pitch_scale = 0.6
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## An [interact] member (InteractArbiter): a maintenance room's fuse box or workbench, the player at it. (A flat has neither: never ready.)
func interact_ready() -> bool:
	return _station_x() != INF


func interact_x() -> float:
	var x := _station_x()
	return x if x != INF else 0.0                  # (never asked unless interact_ready: a room is a plain Node, it has no position of its own)


func interact_rank() -> int:
	return InteractArbiter.RANK_THING


## The x of the station the player stands at (the nearest), else INF.
func _station_x() -> float:
	if not _fuse_box_active:
		return INF
	var player = get_node_or_null("Player")
	if player == null:
		return INF
	var px: float = player.global_position.x
	# three stations whose reaches meet: the nearest one answers
	var best := INF
	for sx in [_fuse_box_pos.x, _workbench_pos.x, _SPRINKLER_X]:
		if absf(px - sx) < _STATION_REACH and absf(px - sx) < absf(px - best):
			best = sx
	return best


func _maintenance_process(_delta: float) -> void:
	# Two wall/floor stations, each accessed by standing IN FRONT of it (horizontal
	# proximity — a wall box sits above the feet, so a point-distance check can't reach
	# it). Fuse box: fit carried fuses; at 3 the elevator powers on. Workbench: the
	# future upgrade station (placeholder for now).
	if not _fuse_box_active:
		return
	var player = get_node_or_null("Player")
	if player == null:
		return
	var at := _station_x()
	var e_pressed: bool = Input.is_action_just_pressed("interact") and not TutorialManager.interact_guarded() and InteractArbiter.take(self)
	if at == _fuse_box_pos.x:
		HUD.show_world_prompt(self, _fuse_box_prompt(), _fuse_box_pos + Vector2(0, -38))
		if e_pressed:
			_fit_fuses()
	elif at == _SPRINKLER_X:
		HUD.show_world_prompt(self, "Sprinklers  [{interact}] Open", Vector2(_SPRINKLER_X, _FUSE_BOX_Y - 58.0))
		if e_pressed:
			open_sprinklers()
	elif at == _workbench_pos.x:
		HUD.show_world_prompt(self, "Workbench  [{interact}] Upgrade / salvage", _workbench_pos + Vector2(0, -54))
		if e_pressed:
			open_workbench()
	else:
		HUD.hide_world_prompt(self)


func _apt_floor() -> int:
	return int(apartment_id.left(apartment_id.length() - 2))


func _apt_index() -> int:
	return int(apartment_id.substr(apartment_id.length() - 2))


func _spawn_apartment_fire() -> void:
	# Interior fire, gated by the SAME predicate as the corridor door-frame fire
	# (apartment_active_fire_stage): only a burning apartment (door frame alight) has
	# interior fire; a charred one shows scorch + smoke; a doused-this-run or non-burning
	# one shows nothing. Placed with room geometry; joins the "fire_field" group so the
	# extinguisher + burn code find it here.
	var stage := WorldState.apartment_active_fire_stage(_apt_floor(), _apt_index())
	if stage < 0:
		return
	_apt_fire = APARTMENT_FIRE.new()
	_apt_fire.stage = stage
	_apt_fire.span0 = 140.0
	_apt_fire.span1 = _right_x() - 33.0
	_apt_fire.base_y = FIRE_BASE_Y_ROOM
	var eside := WorldState.get_entrance_side(apartment_id)
	_apt_fire.entrance_x = 200.0 if eside == "left" else _right_x() - 93.0
	_apt_fire.seed_salt = apartment_id
	add_child(_apt_fire)
	_apt_fire_was_burning = _apt_fire.any_burning()
	var dark := DarkZones.of(self)                    # the flat's dark zones were laid before its fire was lit: lay them again with the flames in mind (a fire is a true light source)
	if dark != null:
		dark.replan()


# A breached room that burned. Its boss carried a KEY to another apartment — never lose it: the
# boss is recorded dead (its burnt body lies there on every visit) and the key is left in the ashes
# where it stood, once. BLAZE also leaves a couple of smouldering corpses of the pack.
# The apartment FEET line (every actor's collision-bottom when standing) — MEASURED: 353. Enemies
# spawn at origin 321 and physics-settle UP onto it (standard → origin 304, big/crawler → 308, the
# player 320). Anything placed WITHOUT physics (a burnt corpse, a recorded body, a floor drop) must
# be put on these settled lines directly, or it sits ~17px sunk into the floor. See docs/Y_PLANES.md.
const ROOM_FEET_Y := 353.0
const BACK_PLANE_RISE := 14.0      # set-back furniture's scavenge plane: feet 339 — IN FRONT of the furniture's base
								   # (bookshelf/drawers stand at 324; at 328 the player read as standing ON them)
const BACK_SPOT_CLUSTER := 40.0    # flagged nodes this close (x) share one back-plane spot
const EXIT_WALK_BEYOND := 22.0     # how far past the door's face the exit walk carries the player
const ROOM_STD_ORIGIN_Y := 304.0       # standard zombie settled origin (feet 353)
const ROOM_BIG_ORIGIN_Y := 308.0       # big zombie settled origin (feet 353)
const WORLD_DROP := preload("res://scripts/world_drop.gd")   # REST_LIFT (where a drop rests)
const ROOTED_DOOR_CLEAR := 120.0       # an Overgrown Servant wakes to a walker within 80 (enemy_zombie_overgrown.WAKE_RANGE) + the two bodies + a step
const OVERGROWN_SCENE := preload("res://scenes/enemy_zombie_overgrown.tscn")
const ROTTEN_SCENE := preload("res://scenes/enemy_zombie_rotten.tscn")
const SPITTER_SCENE := preload("res://scenes/enemy_zombie_spitter.tscn")
const BREACH_SCENES := {
	"standard": preload("res://scenes/enemy_zombie_standard.tscn"),
	"big": preload("res://scenes/enemy_zombie_big.tscn"),
	"crawler": preload("res://scenes/enemy_zombie_crawler.tscn"),
	"rotten": ROTTEN_SCENE,                                                          # (never dealt to a breach: they come in after you)
	"crawler_rotten": preload("res://scenes/enemy_zombie_crawler_rotten.tscn"),
	"longarm": preload("res://scenes/enemy_zombie_longarm.tscn"),
	"spitter": SPITTER_SCENE,
}

# One seeded enemy starts OUT on the balcony (WorldState.balcony_spawn_pick) — placed on the balcony
# line, a little off-centre. The player on the balcony above can hear it first (balcony listen).
func _seed_on_balcony(z: Node) -> void:
	if balcony_centers.is_empty() or not z.has_method("place_on_balcony"):
		return
	var cx: float = float(balcony_centers[0])
	var jit := float(hash(apartment_id + "balconyx") % 25) - 12.0
	z.position.x = cx + jit
	z.place_on_balcony(cx, ROOM_STD_ORIGIN_Y)


func _burnt_breach(stage: int) -> void:
	var list: Array = WorldState.get_breached_room_enemies(apartment_id, 150.0, _x_hi(), 321.0)
	if not list.is_empty():
		var pos: Vector2 = list[0]["position"]
		var key := str(WorldState.current_floor) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
		if not WorldState.killed_zombies.has(key):
			# The KEY stays the spawn key (so the live spawn skips it); the body lies where a
			# settled big zombie would.
			WorldState.killed_zombies[key] = {"x": snappedf(pos.x, 1.0), "y": ROOM_BIG_ORIGIN_Y,
				"floor": WorldState.current_floor, "scene": _own_scene_path(),
				"apartment_id": apartment_id,
				"type": "big" if WorldState.breach_slot_type(apartment_id, 0) == "big" else "standard"}
			var target: String = WorldState.breach_key_target(apartment_id)   # the leader's key, in the ashes
			if target != "":
				WorldState.add_world_drop(WorldState.key_item_for(target), Vector2(pos.x, ROOM_FEET_Y - WORLD_DROP.REST_LIFT), WorldState.current_floor,
					{"target_apartment": target, "scene": _own_scene_path(), "apartment_id": apartment_id})
	if stage == WorldState.FIRE_BLAZE:
		_spawn_burnt_corpses(1 + (hash(apartment_id) % 2))


func _spawn_burnt_corpses(count: int) -> void:
	# A BLAZE-stage apartment: whoever was here burned. Spawn a couple of dead, smouldering
	# zombie corpses (no AI, no collision, no loot) instead of live enemies.
	var zombie_scene = preload("res://scenes/enemy_zombie_standard.tscn")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "burntcorpse" + apartment_id)
	for k in range(count):
		var z = zombie_scene.instantiate()
		# Placed straight onto the settled line (no physics runs on a burnt corpse — at the 321
		# spawn line it lay sunk ~17px into the floor). Local position: this may be a backdrop.
		z.position = Vector2(_burnt_body_x(rng.randf()), ROOM_STD_ORIGIN_Y)
		add_child(z)
		if z.has_method("make_burnt_corpse"):
			z.make_burnt_corpse()


# WHERE A BURNT BODY LIES (owner 2026-12-07, an enemy drawn past a flat's end wall: "enemies might be spawning in seeds still based on a three module rule, but we have some two module apartments now"). The draw was `280 + u * 620`
# - px of the OLD 320 px, three-room flat (113..1073), never carried along when the modules went to 240 px and a flat could be two rooms: it laid bodies up to 300 px past a two-room flat's wall (and up to 67 past a three-room
# one's). A body lies in the same MIDDLE STRETCH of the flat (17 % .. 82 % of its length, so well clear of both end walls: a lying body reaches ~80 px each way) whatever the flat's length.
const BURNT_BODY_FROM := 0.174               # (280 - 113) / 960: where the old stretch began, as a share of the old flat's length
const BURNT_BODY_TO := 0.82                  # (900 - 113) / 960: where it ended


## The x of a burnt body for a draw `u` in 0..1: along this flat's own length (two rooms or three).
func _burnt_body_x(u: float) -> float:
	var length: float = _right_x() - float(LEFT_WALL_X)
	return float(LEFT_WALL_X) + length * (BURNT_BODY_FROM + clampf(u, 0.0, 1.0) * (BURNT_BODY_TO - BURNT_BODY_FROM))


## The stretches of a room's floor nothing may be tipped over on ([x, half width], module px): its hiding places, the dead lying in it and what was dropped round them, the way out to its balcony.
## (The hiding places are read off the plan, not off their StealthSpot nodes: a flat seen from the balcony above has no such nodes, and its piles must lie where they will be when the player gets there.)
func _upheaval_obstacles(module: Node2D, slot: int, has_balcony: bool, fplan: Dictionary) -> Array:
	var out: Array = []
	for it in fplan.get("items", []):
		if Stealth.HIDE_PIECES.has(String(it["id"])):
			out.append([float(it["x"]) + float(it["w"]) * 0.5, float(it["w"]) * 0.5])
	for d in _dead_spots:
		if d["module"] == module:
			out.append([float(d["pos"].x), Upheaval.BODY_GAP])
	if not _riser_spot.is_empty() and WorldState.apartment_corpse(apartment_id).get("slot", -1) == slot:
		out.append([float(_riser_spot["pos"].x) - module.position.x, Upheaval.BODY_GAP + 20.0])
	for c in module.get_children():                  # ...and what people dropped there, unless it lies nearer than the pile would: one drawing on top of another is neither
		if c is Sprite2D and c.is_in_group("breach_nest"):
			for t in nest_meta().get(c.texture.resource_path.get_file().get_basename(), {}).get("things", []):
				if float(t[1]) <= Upheaval.FEET_ROW + 1.0:
					out.append([(float(t[0]) + float(t[2])) / 2.0, (float(t[2]) - float(t[0])) / 2.0 + 2.0])
	if has_balcony:
		var b := FurniturePlanner.balcony_box()
		out.append([b.get_center().x, b.size.x / 2.0])
	return out


func _build_modules(entrance_side: String, live: bool) -> void:
	# The three interior modules + balcony art. `live` also spawns the balcony
	# descent zone (interactive) — passive backdrops get art only.
	var layout = WorldState.get_apartment_layout(apartment_id)
	_span = layout.size()                                      # two rooms or three
	var built_modules: Array = []
	var corner_info: Array = []                                # per module: are its two back corners bare (the doorways' hiding places)
	var breached: bool = WorldState.get_door_state(apartment_id) == WorldState.DoorState.BREACHED
	var turned_over: bool = Upheaval.turned_over(apartment_id) and not (WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apartment_id))      # somebody has been through it (scripts/upheaval.gd)
	for i in range(layout.size()):
		var scene_path: String
		var charred_flat: bool = WorldState.is_apartment_charred(_apt_floor(), _apt_index())
		var fplan: Dictionary = {}            # a room the PLANNER lays (scripts/furniture_planner.gd) rather than a baked module — {} for the baked ones
		if WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apartment_id):
			var module_index = i if entrance_side == "left" else 2 - i
			scene_path = MODULE_SCENES[TUTORIAL_LAYOUTS[apartment_id][module_index]]
		else:
			fplan = furniture_plan_for(apartment_id, i, layout[i], breached, charred_flat)
			scene_path = FURNITURE_SHELL_DIR + String(fplan["shell"]) + ".tscn" if not fplan.is_empty() else baked_scene_for(apartment_id, i, layout[i])
		var scene = load(scene_path)
		var instance = scene.instantiate()
		instance.position.x = LEFT_WALL_X + (i * MODULE_WIDTH)
		instance.position.y = 224
		instance.add_to_group("room_module")
		add_child(instance)
		built_modules.append(instance)
		apply_run_art(instance, WorldState.current_run)
		if not fplan.is_empty():
			RoomFurniture.build(instance, fplan, apartment_id, WorldState.current_run)
			if not passive:
				StealthSpot.add_for(instance, fplan)           # the wardrobes / cupboards you can hide in, each with its prompt (docs/STEALTH_SPACES.md)
		if charred_flat:
			apply_burnt_art(instance)          # the fire's worst stage: the room is a blackened husk (tools/art/burnt.py)
		else:
			OPEN_FURNITURE.attach(instance, apartment_id, WorldState.current_run)      # drawers / doors that open once searched
		var story_role := breach_nest_role(apartment_id, entrance_side, i) if (breached and not charred_flat) else ""
		if story_role == "" and not breached and not charred_flat:
			var dead := WorldState.apartment_corpse(apartment_id)
			if not dead.is_empty() and int(dead["slot"]) == i and not (WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apartment_id)):
				# a riser flat draws the story WITHOUT the body: a real zombie lies there (_spawn_riser)
				story_role = ("rise_" if WorldState.apartment_riser(apartment_id) else "corpse_") + str(dead["side"])
		if story_role != "":
			_add_breach_nest(instance, i, story_role)
		# The module's background ColorRect (+ its Label) is a Control that
		# defaults to MOUSE_FILTER_STOP, so it swallows every world click over
		# the apartment — click-to-move dies inside rooms (works in hallways,
		# whose backdrop is a Sprite). Make all module Controls click-through.
		for ctrl in _all_controls(instance):
			ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# The room-type label (e.g. "Study") is a big default-font Label that reads
		# huge and blurry once the camera zooms in — swap to the small pixel font.
		var room_label = instance.get_node_or_null("ColorRect/Label")
		if room_label != null:
			room_label.add_theme_font_override("font", UI_FONT)
			room_label.add_theme_font_size_override("font_size", 16)
		# Study/dining modules carry a Balcony node; reveal it only on a real
		# balcony slot (seeded pairs). Art shows on BOTH halves of a pair; only
		# the TOP gets a descent trigger, so descent is one-and-done.
		var bal_node = instance.get_node_or_null("Balcony")
		if bal_node != null:
			var show_balcony = WorldState.is_balcony_slot(apartment_id, i)
			bal_node.visible = show_balcony
			if show_balcony:
				balcony_centers.append(float(LEFT_WALL_X + i * MODULE_WIDTH + BalconyGeo.CENTER_DX))
			# Natural daylight spills IN from the balcony window (moonlit at night) — so a
			# balcony apartment is never pitch black even with the power out. Shown on the
			# backdrop too, so a balcony seen during a descent pan is lit.
			if show_balcony:
				# (from the middle of the doorway, just under its lintel — scripts/balcony_geo.gd)
				var bdoor := Vector2(LEFT_WALL_X + i * MODULE_WIDTH + BalconyGeo.CENTER_DX, BalconyGeo.LINTEL_Y + 16.0)
				var win = load("res://scripts/floor_lighting.gd").make_room_window_light(bdoor)
				add_child(win)
				# A slanting daylight beam through the balcony door (see window_beam.gd).
				var bbeam = load("res://scripts/window_beam.gd").new()
				add_child(bbeam)
				bbeam.setup(bdoor, 1.1, 1.0, live)
				# THE CITY BEYOND THE RAIL, alive (scripts/city_fx.gd): small fires + distant blasts on the towers, and at
				# night the looping pixel rain past the railing with ripples on the wet tiles. Module-local coordinates.
				# Round 33: the city itself is a layer over the art, CLIPPED to the bare-view pixels (so the rail, doors and walls stay
				# in front) and drawn wider than the opening, sliding a few px as you walk past (scripts/city_view.gd); the fires etc.
				# ride it, the rain stays put.
				var cv = _make_balcony_city(WorldState.current_run)
				if cv != null:
					bal_node.add_child(cv)
				var cfx = load("res://scripts/city_fx.gd").new()
				cfx.name = "CityFx"
				bal_node.add_child(cfx)
				cfx.setup_balcony(WorldState.current_run, live, absi(hash(apartment_id + "_bal_" + str(i))), cv.far if cv != null else null)
			# A zone on EVERY revealed balcony (top AND bottom of a pair): the top
			# offers the descent, the bottom just lets the player step out onto its
			# plane / listen — the zone gates the actual climb-down on
			# is_balcony_descendable, so a bottom balcony is a viewpoint dead-end.
			if live and show_balcony:
				var zone = preload("res://scenes/balcony_zone.tscn").instantiate()
				zone.apartment_id = apartment_id
				zone.slot = i
				zone.position = Vector2(LEFT_WALL_X + i * MODULE_WIDTH + BalconyGeo.CENTER_DX, 334)
				add_child(zone)

		# WALL WINDOW on every NON-balcony module (a balcony module already has its balcony
		# window). Seeded LEFT or RIGHT (WorldState.apartment_window_side) — the two slots let
		# a future module-art pass vary which walls are glazed. Sits in the anchor-free TOP wall
		# band (world y MODULE_WINDOW_Y ~252) so it NEVER overlaps a scavenge node (anchors are
		# at furniture level, world y >= ~300). Added on the passive backdrop too (light only),
		# so a balcony descent pan shows the neighbouring flat's windows lit.
		var has_balcony := bal_node != null and WorldState.is_balcony_slot(apartment_id, i)
		_apply_balcony_strip(instance, has_balcony)
		# OVERGROWTH (owner round 26): ivy, vines, weeds, a houseplant — how much is depth × run
		# (scripts/overgrowth.gd), where is this module's growth map. None in a breached flat or one holding
		# one of the dead (their story is the point) or the fixed tutorial flats.
		if has_balcony and not breached and not (WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apartment_id)) \
				and WorldState.apartment_fire_stage(_apt_floor(), _apt_index()) < WorldState.FIRE_BLAZE:
			ROOM_GROWTH.add_balcony_to(instance, _apt_floor(), apartment_id, i, WorldState.current_run)
		if story_role == "" and not breached and not (WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apartment_id)):
			# (the rot first: floors 20-13 and, thinning, down to 10 - scripts/rot.gd; the plants lie over it)
			var live_map: Dictionary = ROOM_GROWTH.map_for_plan(fplan, _window_frame(i, layout[i], scene_path, has_balcony)) if not fplan.is_empty() else {}
			for theme in ["green", "rot"]:
				ROOM_GROWTH.add_to(instance, String(instance.scene_file_path).get_file().get_basename(), _apt_floor(), apartment_id, i, WorldState.current_run, has_balcony,
					WorldState.apartment_fire_stage(_apt_floor(), _apt_index()), live_map, theme)
		# The module's LAMPS (scripts/apartment_lights.gd): its drawn fixtures lit or not, steady /
		# flickering / cutting out — seeded per flat + run, so no two flats light alike. Live and
		# backdrop alike (a balcony descent sees the flat below lit the same way).
		var lamps = load("res://scripts/apartment_lights.gd").new()
		lamps.name = "Lamps%d" % i
		add_child(lamps)
		lamps.setup(instance, apartment_id, i, WorldState.current_run,
			WorldState.apartment_fire_stage(_apt_floor(), _apt_index()), has_balcony)
		if not has_balcony:
			var wlx: float = _window_x(i, layout[i], scene_path, not fplan.is_empty())
			var window = load("res://scripts/apartment_window.gd").new()
			# The window is part of the MODULE (just above its art, below its scavenge nodes) so a piece of furniture drawn in
			# the module's FRONT layer can stand across it (owner round 36e: "there is never anything blocking part or all of
			# the view of the windows") — see _add_front_art. Same world position as before (module origin + local).
			instance.add_child(window)
			_place_before_anchors(instance, window)
			window.setup(Vector2(wlx, MODULE_WINDOW_Y - instance.position.y), live, absi(hash(apartment_id + "_win_" + str(i))), _apt_floor())
		if turned_over and not charred_flat and not _is_cabinet_room(apartment_id, i, layout[i]):
			Upheaval.add_to(instance, apartment_id, i, layout[i], style_of(scene_path, layout[i], fplan), _upheaval_obstacles(instance, i, has_balcony, fplan), live)
		# DEPTH AND LIGHT (scripts/room_depth.gd, round 49s): the shade a room keeps where light does not reach (ceiling, corners, away from its daylight) and, in a planned
		# room, each piece's own shadow thrown on the wall behind it, away from the window by day and from a lit lamp by night. Live and backdrop alike.
		var day_x: float = BalconyGeo.CENTER_DX if has_balcony else _window_x(i, layout[i], scene_path, not fplan.is_empty())
		# (what the doorways' hiding places need to know of this room: are its back corners bare — _add_doorway_hides, after the loop)
		corner_info.append(_bare_corners(instance, fplan, has_balcony) if (live and not charred_flat and not (WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apartment_id))) else {})
		RoomDepth.add_to(instance, {"width": MODULE_WIDTH, "end_l": i == 0, "end_r": i == layout.size() - 1, "day_x": day_x, "run": WorldState.current_run,
			"planned": not fplan.is_empty() and not charred_flat, "charred": charred_flat, "balcony": has_balcony, "lamps": lamps})
		if not fplan.is_empty() and not has_balcony:
			var first := i == 0
			var last := i == layout.size() - 1
			RoomFurniture.raise_over_window(instance, day_x, func(x: int, y: int): return RoomDepth.shade_at(x, y, MODULE_WIDTH, first, last, day_x, WorldState.current_run))
		_add_front_art(instance, has_balcony, charred_flat)
		_add_over_art(instance, charred_flat)

	# THE WALL BESIDE A DOORWAY is a place to hide (Stealth.WALL_HIDE, stealth_spot.gd): one per doorway, standing flat against whichever side of its wall hides them.
	if live:
		_add_doorway_hides(corner_info, entrance_side)
		hide_dropped = StealthSpot.supersede(self, built_modules)         # ONE hiding place to a stretch of floor: the best of any that crowd each other, the rest are only furniture (Stealth.SPOT_GAP, round 53h)
	# DARK ZONES (scripts/dark_zones.gd, owner 2026-12-06): by night a stretch of this flat's back wall where its lamps and windows leave it really dark is a TRUE dark place — drawn
	# black, the only place the dark can be hidden in. Live and backdrop alike (a balcony descent sees the flat below the same).
	_add_dark_zones(layout.size(), entrance_side)

	# The walls BETWEEN the modules (and at both ends), drawn in live perspective so the flat reads
	# as the inside of a box and each doorway shows the right face from either side
	# (scripts/module_walls.gd). Visual only. Added after the modules/windows so it draws over them.
	var walls = load("res://scripts/module_walls.gd").new()
	walls.name = "ModuleWalls"
	add_child(walls)
	walls.setup(built_modules, float(LEFT_WALL_X), float(MODULE_WIDTH), entrance_side)
	walls.set_breached(breached, apartment_id)          # a breached flat's front door is torn out (module_walls._front_door_breached)
	# The flat's frame — ceiling slab + end walls in cross-section — replacing the stone tiles
	# (scripts/room_shell.gd). After the walls so their front cuts run up into the slab.
	var shell = load("res://scripts/room_shell.gd").new()
	shell.name = "RoomShell"
	add_child(shell)
	var tb := StairPan.clean_bounds(get_node_or_null("TileMapLayer"))
	shell.setup(tb, [float(LEFT_WALL_X), _right_x()])
	_set_default_end_eyes()

	# One storm driver per LIVE night apartment: rain hiss + synced lightning/thunder across
	# all the windows just built. Skipped on passive backdrops and on day/afternoon runs.
	if live and WorldState.current_run == 3:
		add_child(load("res://scripts/apartment_storm.gd").new())


## The flat's dark zones: planned from the lights it now has, never over the FRONT door (DOOR_CLEAR each side of it: the way out, and the exit prompt is its own). A doorway between two rooms is
## allowed one - a dark passage or doorway is exactly what the owner pointed at (This War of Mine) - and the dark gaps between a flat's pools of light fall on its partitions as often as not.
const DARK_ZONE_DOOR_CLEAR := 40.0
const DARK_ZONE_END_CLEAR := 12.0


func _add_dark_zones(module_count: int, entrance_side: String) -> void:
	var left_x: float = float(LEFT_WALL_X)
	var right_x: float = left_x + float(MODULE_WIDTH * module_count)
	var door_x: float = left_x if entrance_side == "left" else right_x
	var excl: Array = [Vector2(door_x - DARK_ZONE_DOOR_CLEAR, door_x + DARK_ZONE_DOOR_CLEAR)]
	DarkZones.build_flat(self, _apt_floor(), apartment_id, Vector2(left_x + DARK_ZONE_END_CLEAR, right_x - DARK_ZONE_END_CLEAR), excl, _dark_zone_view(right_x))


## What this flat's camera shows, for the dark zones' second rule (scripts/dark_zones.gd `view_span`): the half-width of the screen and the limits the camera is pinned between - the very numbers
## `_fit_view_and_walls` gives the live camera, worked out without one (a passive backdrop has none).
func _dark_zone_view(right_x: float) -> Dictionary:
	var half_view: float = _room_half_view()
	var half_t: float = load("res://scripts/module_walls.gd").HALF_T
	var lim: Vector2 = load("res://scripts/room_shell.gd").camera_limits_x(float(LEFT_WALL_X) + half_t, right_x - half_t, half_view)
	return {"half": half_view, "lo": floorf(lim.x), "hi": ceilf(lim.y), "off": DarkZones.CAM_OFFSET_X}


var hide_dropped: Array = []          # the piece ids of the hiding places this flat laid and then gave up to a better one close by (StealthSpot.supersede): tests and the census read it

## What a doorway's hiding place needs to know about one room (owner round 49t: "hiding up against a module wall for enemies to pass by"): is each of its two back
## corners bare? {"l": bool, "r": bool} for the module's own left / right edge. What stands in the room is read from its furniture plan; a baked room (a breach room, a story
## room) from its clear-floor skyline (assets/rooms/growth_meta.json) plus whatever its story laid on the floor there (the dead, dropped things). A room that knows neither
## has no bare corner. A balcony's doors take the left of their module.
func _bare_corners(module: Node2D, fplan: Dictionary, has_balcony: bool) -> Dictionary:
	var standing: Array = []
	var skyline: Array = []
	if not fplan.is_empty():
		standing = StealthSpot.standing_spans(fplan)
	else:
		skyline = ROOM_GROWTH.map_for(String(module.scene_file_path).get_file().get_basename()).get("up_floor", [])
		if skyline.is_empty():
			return {"l": false, "r": false}
		for c in module.get_children():                 # the story's own things on the floor: nobody presses into a corner a body lies in, or a dropped bag
			if not (c is Sprite2D) or (c as Sprite2D).texture == null:
				continue
			var sp := c as Sprite2D
			if sp.is_in_group("nest_dead"):
				standing.append([sp.position.x, sp.position.x + float(sp.texture.get_width()) * absf(sp.scale.x)])
			elif sp.is_in_group("breach_nest"):
				standing.append_array(_nest_corner_spans(sp))
	return {"l": not has_balcony and StealthSpot.wall_is_bare("l", standing, skyline), "r": StealthSpot.wall_is_bare("r", standing, skyline)}


## ONE hiding place per doorway (Stealth.WALL_HIDE): at each doorway between two rooms, and at the flat's front door — wherever a side of its wall has a bare corner.
## `corners[i]` = `_bare_corners` of module i ({} for a module that takes none: a burnt room, a tutorial flat).
func _add_doorway_hides(corners: Array, entrance_side: String) -> Array:
	var made: Array = []
	var n: int = corners.size()
	for b in range(0, n + 1):
		var xb: float = float(LEFT_WALL_X + b * MODULE_WIDTH)
		var left_room: Dictionary = corners[b - 1] if b > 0 else {}
		var right_room: Dictionary = corners[b] if b < n else {}
		var partition: bool = b > 0 and b < n
		var front_door: bool = (b == 0 and entrance_side == "left") or (b == n and entrance_side == "right")
		if not (partition or front_door):
			continue                    # the solid end wall: nothing passes it
		var spot := StealthSpot.add_doorway(self, xb, partition, {"l": bool(left_room.get("r", false)), "r": bool(right_room.get("l", false))})
		if spot != null:
			made.append(spot)
	return made


## Which of a story overlay's two back corners hold something (marks, dropped things): the module-local span of each corner whose floor band carries more than a few
## of the overlay's pixels. Read off the overlay's own image, once per room build.
const NEST_CORNER_W := 30
const NEST_CORNER_ROWS := [96, 124]
const NEST_CORNER_PIXELS := 24
static func _nest_corner_spans(nest: Sprite2D) -> Array:
	var out: Array = []
	var img: Image = nest.texture.get_image()
	if img == null or img.is_empty():
		return out
	if img.is_compressed():
		img.decompress()
	var w: int = img.get_width()
	var x_off: float = nest.position.x - (float(w) * 0.5 if nest.centered else 0.0)
	for corner in [[0, NEST_CORNER_W], [w - NEST_CORNER_W, w]]:
		var n := 0
		for y in range(int(NEST_CORNER_ROWS[0]), mini(int(NEST_CORNER_ROWS[1]), img.get_height())):
			for x in range(maxi(0, int(corner[0])), mini(w, int(corner[1]))):
				if img.get_pixel(x, y).a > 0.5:
					n += 1
		if n > NEST_CORNER_PIXELS:
			out.append([x_off + float(corner[0]), x_off + float(corner[1])])
	return out


# A BREACH ROOM shows what happened there (owner rounds 21b/21c — "logical and immersive", and SHORT:
# "we don't need a corpse to have dragged itself across all three modules"): tools/art/nest.py draws
# each module variant in roles — DOOR (the front door's room: splinters, the keys dropped, a shoe, a
# spilt bag, bare bloody prints coming in), KILL (where they were caught: a hand slid down the wall, a
# pool, a few steps of drag, the dead), DOORKILL (both in the door's room) — each for the door on the
# LEFT (_l, the story runs left → right) or RIGHT (_r). Per flat (WorldState.breach_story_split) the
# resident either got a room further (DOOR + KILL) or not (DOORKILL); the third room is untouched. An
# ORDINARY flat may have one of the dead (CORPSE, WorldState.apartment_corpse). Flies gather where the
# art says (nest_meta.json). Live + balcony backdrop.
const MODULE_ANIM := preload("res://scripts/module_anim.gd")
const NEST_META_PATH := "res://assets/rooms/nest_meta.json"
static var _nest_meta: Dictionary = {}
var _dead_spots: Array = []            # [{module, pos, name}] — the drawn dead, searchable (round 21c)
var _riser_spot: Dictionary = {}       # {pos (room space, its feet on the floor), dir} — round 22


static func breach_nest_role(apt: String, entrance_side: String, slot: int) -> String:
	# "" = this room is untouched
	var left := entrance_side == "left"
	var i := slot if left else 2 - slot                  # 0 = the front door's room, 1 the next, 2 the far end
	var side := "_l" if left else "_r"
	if WorldState.breach_story_split(apt):
		return ["door", "kill", ""][i] + (side if i < 2 else "")
	return "doorkill" + side if i == 0 else ""


static func nest_meta() -> Dictionary:
	if _nest_meta.is_empty() and FileAccess.file_exists(NEST_META_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(NEST_META_PATH))
		if parsed is Dictionary:
			_nest_meta = parsed
	return _nest_meta


func _add_breach_nest(module: Node, _slot: int, role: String) -> void:
	var art = module.get_node_or_null("Art")
	if not (art is Sprite2D) or art.texture == null:
		return
	var base: String = art.texture.resource_path.get_basename()
	for suffix in ["_r2", "_r3"]:
		if base.ends_with(suffix):
			base = base.substr(0, base.length() - suffix.length())
	var path := base + "_nest_" + role + ".png"
	if not ResourceLoader.exists(path):
		return
	var nest := Sprite2D.new()
	nest.name = "BreachNest"
	nest.texture = load(path)
	nest.centered = art.centered
	nest.position = art.position
	nest.scale = art.scale
	nest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nest.set_meta("role", role)
	nest.add_to_group("breach_nest")
	module.add_child(nest)
	var after: Node = module.get_node_or_null("StripArt")
	if after == null:
		after = art
	module.move_child(nest, after.get_index() + 1)
	# flies over the pool / the dead, where the art put them (module space = the art's top-left)
	var origin: Vector2 = art.position - (art.texture.get_size() * 0.5 if art.centered else Vector2.ZERO)
	var entry: Dictionary = nest_meta().get(path.get_file().get_basename(), {})
	_add_nest_dead(module, nest, base + "_nest_" + role + "_dead.png", entry.get("dead", []), origin, art.scale)
	for f in entry.get("flies", []):
		_nest_anim(module, origin + Vector2(float(f[0]), float(f[1])), "flies", 0, "1a1414", 12, 7)
	# each body drawn there can be searched (_setup_dead_bodies, once the room's anchors are dealt)
	var k := 0
	for b in entry.get("bodies", []):
		var nm := "dead_%d_%d" % [_slot, k] + ("_r%d" % WorldState.current_run if role.begins_with("corpse") else "")
		_dead_spots.append({"module": module, "pos": origin + Vector2(float(b[0]), float(b[1])), "name": nm})
		k += 1
	var r = entry.get("riser", null)
	if r is Array and r.size() >= 3:
		_riser_spot = {"pos": (module as Node2D).position + origin + Vector2(float(r[0]), float(r[1])), "dir": float(r[2])}


## The lying dead of a story are their OWN layer (tools/art/nest.py, owner round 37): one sprite per body, cut out of the module's
## `<name>_nest_<role>_dead.png` by the rects the meta records, laid right over the overlay. They draw under the player like the rest
## of the art — except that corpse_depth.gd sorts each body by its feet row: a body level with the player (or nearer) is drawn over them, so the
## player walks BEHIND it (owner round 48h) — a player at the bookshelf is hidden to the knees by the body lying in front of it. `feet_off` = rows
## from a sprite's top to the body's underside.
func _add_nest_dead(module: Node, nest: Node, dead_path: String, rects: Array, origin: Vector2, art_scale: Vector2) -> void:
	if rects.is_empty() or not ResourceLoader.exists(dead_path):
		return
	var tex: Texture2D = load(dead_path)
	if tex == null:
		return
	var at_index: int = nest.get_index() + 1
	for r in rects:
		if not (r is Array) or r.size() < 5:
			continue
		var x0: int = maxi(0, int(r[0]))
		var y0: int = maxi(0, int(r[1]))
		var x1: int = mini(tex.get_width() - 1, int(r[2]))
		var y1: int = mini(tex.get_height() - 1, int(r[3]))
		if x1 < x0 or y1 < y0:
			continue
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
		var spr := Sprite2D.new()
		spr.name = "NestDead"
		spr.texture = atlas
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = art_scale
		spr.position = origin + Vector2(x0, y0) * art_scale
		spr.set_meta("feet_off", float(int(r[4]) - y0))
		spr.add_to_group("nest_dead")
		module.add_child(spr)
		module.move_child(spr, at_index)
		at_index += 1


func _nest_anim(module: Node, at: Vector2, kind: String, fall: int, col: String, w: int, h: int) -> void:
	var a := Node2D.new()
	a.position = at
	a.set_meta("kind", kind)
	a.set_meta("fall", fall)
	a.set_meta("color", col)
	a.set_meta("w", w)
	a.set_meta("h", h)
	if kind == "flies":
		a.z_index = CorpseDepth.Z + 1        # over the bodies (a body in front of the player is z 2)
	a.set_script(MODULE_ANIM)
	a.add_to_group("breach_nest_anim")
	module.add_child(a)


## FURNITURE AS ASSETS (owner round 47): which rooms are laid by the PLANNER from a seed instead of shown as a baked module. An ORDINARY flat's room of a type the planner has recipes
## for (bedrooms so far) — never a breached / burnt flat, the room that holds one of the dead, or the fixed tutorial flats: their stories are baked into the legacy art (nest overlays, burnt
## looks, scripted nodes) and stay on it. Seeded per (flat, slot) and NOT per run — the furniture is a physical feature of the flat (the run only changes its condition). {} = keep the
## baked module. Otherwise the plan (FurniturePlanner.plan): {style, shell, items, anchors, lights}.
const FURNITURE_SHELL_DIR := "res://scenes/Room_Shells/"
static var _furniture_plans: Dictionary = {}


static func furniture_plan_for(apt: String, slot: int, room_type: String, breached: bool, charred: bool) -> Dictionary:
	if breached or charred or not FurniturePlanner.handles(room_type):
		return {}
	if WorldState.is_first_run and TUTORIAL_LAYOUTS.has(apt):
		return {}
	var dead: Dictionary = WorldState.apartment_corpse(apt)
	if not dead.is_empty() and int(dead["slot"]) == slot:
		return {}
	if _is_cabinet_room(apt, slot, room_type):
		return {}                                            # the one living room that holds the GUN CABINET stays its baked module (the cabinet is drawn into it)
	var seed_ := hash(str(WorldState.master_seed) + "furn" + apt + ":" + str(slot))
	var style := FurniturePlanner.pick_style(room_type, seed_)
	if style == "":
		return {}
	var side := "" if WorldState.is_balcony_slot(apt, slot) else WorldState.window_side_of(baked_scene_for(apt, slot, room_type), apt, slot)
	var key := "%s|%s|%d|%s" % [room_type, style, seed_, side]            # a plan is a pure function of these: a live room and its pan backdrop share it
	if not _furniture_plans.has(key):
		if _furniture_plans.size() > 200:
			_furniture_plans.clear()
		var ctx := {"window": side}
		if side == "":                                       # a BALCONY slot (study / dining only): the doors go in the back wall at x 4..96 — nothing stands, hangs or lies there
			ctx["blocked"] = [FurniturePlanner.balcony_box()]
		_furniture_plans[key] = FurniturePlanner.plan(room_type, style, seed_, ctx)
	return _furniture_plans[key]


## The STYLE of a room (FurniturePlanner's: "den", "country"...): the plan's own, or for a painted room the one whose recipe says it is that module (`legacy`). "" for a module nothing describes.
static func style_of(scene_path: String, room_type: String, fplan: Dictionary) -> String:
	if not fplan.is_empty():
		return String(fplan["style"])
	var idx: int = MODULE_VARIANTS.get(room_type, []).find(scene_path)
	for s in FurniturePlanner.styles_of(room_type):
		if idx >= 0 and int(FurniturePlanner.recipe(room_type, String(s["style"])).get("legacy", -1)) == idx:
			return String(s["style"])
	return ""


## Is this room the living room that shows the gun cabinet (WorldState.gun_cabinet_slot)? It is never planned: the cabinet, its glass, its key and its looted looks are baked into that module.
static func _is_cabinet_room(apt: String, slot: int, room_type: String) -> bool:
	return room_type == "living_room" and WorldState.gun_cabinet_slot(apt) == slot


## The BAKED module for a room whose type the planner lays: the old module of the SAME style the planner would have given it (FurniturePlanner recipe `legacy`), so a flat that
## becomes a story room in a later run (breached, burnt, one of the dead) keeps its wallpaper, floor and character. Any other room type: module_scene_for.
static func baked_scene_for(apt: String, slot: int, room_type: String) -> String:
	if FurniturePlanner.handles(room_type) and not _is_cabinet_room(apt, slot, room_type):
		var style := FurniturePlanner.pick_style(room_type, hash(str(WorldState.master_seed) + "furn" + apt + ":" + str(slot)))
		var vs: Array = MODULE_VARIANTS.get(room_type, [])
		var idx := int(FurniturePlanner.recipe(room_type, style).get("legacy", -1))
		if idx >= 0 and idx < vs.size():
			return vs[idx]
	return module_scene_for(apt, slot, room_type)


static func module_scene_for(apt: String, slot: int, room_type: String) -> String:
	# The variant scene this apartment's module shows (seeded, stable across runs).
	var vs: Array = MODULE_VARIANTS.get(room_type, [])
	if vs.is_empty():
		return MODULE_SCENES[room_type]
	return vs[WorldState.module_variant_index(apt, slot, room_type, vs.size())]


## The panning city over a balcony doorway (round 33): module-local, like the art. null if the art isn't there (never a crash).
func _make_balcony_city(run: int) -> Node2D:
	var CF = load("res://scripts/city_fx.gd")
	var m: Dictionary = CF.meta()
	var tex_path := "res://assets/city/balcony_city_%d.png" % clampi(run, 1, 3)
	var mask_path := "res://assets/city/balcony_view_mask_%d.png" % clampi(run, 1, 3)
	if not ResourceLoader.exists(tex_path) or not ResourceLoader.exists(mask_path):
		return null
	var cv = load("res://scripts/city_view.gd").new()
	cv.name = "City"
	cv.setup_view(float(m.get("pan", 0)), Vector2(BalconyGeo.CENTER_DX, BalconyGeo.LINTEL_Y - 224.0 + 30.0))
	cv.set_mask_texture(load(mask_path), Vector2.ZERO)
	var view := Sprite2D.new()
	view.name = "View"
	view.texture = load(tex_path)
	view.centered = false
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.material = CF.unshaded()
	var origin: Array = m.get("city_origin", [0, 0])
	view.position = Vector2(float(origin[0]), float(origin[1]))
	cv.far.add_child(view)
	cv.add_near("res://assets/city/balcony_near_%d.png" % clampi(run, 1, 3), view.position, m.get("_sizes", {}), _apt_floor())   # the roofs across the way
	return cv


## A CHARRED flat (WorldState.is_apartment_charred) shows each module's BURNT art — the same room, every piece where it
## was, but a blackened husk (tools/art/burnt.py → <name>_burnt.png, _burnt_strip.png, _burnt_floor_ext.png, and
## balcony_burnt.png). Its live details (a dripping fridge, a humming TV) are gone with the rest. Never an error: a
## texture with no burnt version keeps what it has.
static func apply_burnt_art(module: Node) -> void:
	for n in ["Art", "StripArt", "Balcony/BalconyArt"]:
		var spr = module.get_node_or_null(n)
		if not (spr is Sprite2D) or spr.texture == null or spr.texture.resource_path == "":
			continue
		var base: String = spr.texture.resource_path.get_basename()
		var is_strip: bool = base.ends_with("_strip")
		if is_strip:
			base = base.substr(0, base.length() - 6)
		for suffix in ["_r3", "_r2"]:
			if base.ends_with(suffix):
				base = base.substr(0, base.length() - suffix.length())
				break
		var p: String = base + "_burnt" + ("_strip" if is_strip else "") + ".png"
		if ResourceLoader.exists(p):
			spr.texture = load(p)
	var anims = module.get_node_or_null("Anims")
	if anims != null:
		anims.queue_free()


static func apply_run_art(module: Node, run: int) -> void:
	# The same furniture, more ruined as the arc goes on: run 2 (afternoon) and run 3 (night) swap
	# the module's art for its <name>_r2 / _r3 textures (tools/art: pixlib.run_looks — damp,
	# cracks, peeled paper, holes, mould, blood, debris). Nodes don't move. The end-wall floor wedges
	# follow on their own: module_walls reads <art>_floor_ext.png, and each run texture has its own.
	# A texture without a run version (tutorial modules) keeps its morning look.
	if run < 2:
		return
	for n in ["Art", "StripArt", "Balcony/BalconyArt"]:
		var spr = module.get_node_or_null(n)
		if not (spr is Sprite2D) or spr.texture == null or spr.texture.resource_path == "":
			continue
		var base: String = spr.texture.resource_path.get_basename()
		if base.ends_with("_strip"):
			base = base.substr(0, base.length() - 6)
		for r in range(run, 1, -1):
			var p: String = base + "_r%d" % r + ("_strip" if n == "StripArt" else "") + ".png"
			if ResourceLoader.exists(p):
				spr.texture = load(p)
				break


## The column of module `i` its window hangs on. A painted room's own drawing says where (WorldState.window_x_of). A LAID-OUT room keeps the wall clear at the usual place, on the wall it has as a story room.
func _window_x(i: int, room_type: String, scene_path: String, planned: bool) -> float:
	if not planned:
		return WorldState.window_x_of(scene_path, apartment_id, i)
	return MODULE_WINDOW_INSET if WorldState.window_side_of(baked_scene_for(apartment_id, i, room_type), apartment_id, i) == "left" else MODULE_WIDTH - MODULE_WINDOW_INSET


## The box of this planned room's window, frame and sill, in the module's own px (empty where the balcony doors are).
func _window_frame(i: int, room_type: String, scene_path: String, has_balcony: bool) -> Rect2:
	if has_balcony:
		return Rect2()
	return FurniturePlanner.window_box("left" if _window_x(i, room_type, scene_path, true) < MODULE_WIDTH * 0.5 else "right").grow(2.0)


## Put `node` in the module's draw order just below its scavenge nodes (the first Marker2D) and above its art + overlays.
static func _place_before_anchors(module: Node, node: Node) -> void:
	var idx := module.get_child_count() - 1
	for k in range(module.get_child_count()):
		if module.get_child(k) is Marker2D:
			idx = k
			break
	module.move_child(node, mini(idx, module.get_child_count() - 1))


## The module's FRONT layer (tools/art: pixlib.finish_module front_fn / front_strip_fn): furniture drawn ABOVE the runtime
## window, so a table, a stack of presents or a bunch of balloons can stand across it. `<art>_front.png` always shows,
## `<art>_front_strip.png` follows the balcony strip (hidden on a balcony slot — and a window only exists when it shows). A
## charred flat shows each as its burnt husk (`_burnt_front*.png`); a texture with no front layer adds nothing.
func _add_front_art(module: Node, has_balcony: bool, charred: bool) -> void:
	var art = module.get_node_or_null("Art")
	if not (art is Sprite2D) or art.texture == null or art.texture.resource_path == "":
		return
	var base: String = art.texture.resource_path.get_basename()
	for suffix in ["_burnt", "_r3", "_r2"]:
		if base.ends_with(suffix):
			base = base.substr(0, base.length() - suffix.length())
			break
	for part in ["", "_strip"]:
		var path: String = base + ("_burnt" if charred else "") + "_front" + part + ".png"
		if not ResourceLoader.exists(path):
			continue
		var spr := Sprite2D.new()
		spr.name = "FrontArt" if part == "" else "FrontStrip"
		spr.texture = load(path)
		spr.centered = art.centered
		spr.position = art.position
		spr.scale = art.scale
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.visible = not (part == "_strip" and has_balcony)
		module.add_child(spr)
		_place_before_anchors(module, spr)


## Furniture that stands NEARER than the lane (a toppled chair whose lowest edge is below the row every actor's feet stand on) has to
## draw over actors, not under them (owner round 45b: "that chair could potentially be in front of enemies and player as it's lower on
## the plane"). tools/art/pixlib.py cuts those pieces out of each look's finished art as `<art>_over[_r2|_r3].png`; this lays it above
## the actor layer (z 1) and a body lying in front of the player (CorpseDepth.Z). A burnt flat has none.
const OVER_ART_Z := 3


static func over_art_candidate(art_path: String) -> String:
	var base: String = art_path.get_basename()
	if base.ends_with("_burnt"):
		return ""
	var look := ""
	for sfx in ["_r3", "_r2"]:
		if base.ends_with(sfx):
			look = sfx
			base = base.left(base.length() - sfx.length())
			break
	return base + "_over" + look + ".png"


static func over_art_path(art_path: String) -> String:
	var path := over_art_candidate(art_path)
	return path if path != "" and ResourceLoader.exists(path) else ""


func _add_over_art(module: Node, charred: bool) -> void:
	var art = module.get_node_or_null("Art")
	if charred or not (art is Sprite2D) or art.texture == null or art.texture.resource_path == "":
		return
	var path := over_art_path(art.texture.resource_path)
	if path == "":
		return
	var spr := Sprite2D.new()
	spr.name = "OverArt"
	spr.texture = load(path)
	spr.centered = art.centered
	spr.position = art.position
	spr.scale = art.scale
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = OVER_ART_Z
	module.add_child(spr)


func _apply_balcony_strip(module: Node, has_balcony: bool) -> void:
	# A balcony-capable room (study / dining) may stand furniture where the balcony doors go
	# (x 4..96) when this slot has NO balcony: its art is the module's StripArt sprite and its
	# nodes carry metadata/balcony_strip. On a balcony slot both go — the doors are there instead —
	# and the nodes are removed NOW (not queue_free), before the anchor pass counts them.
	var strip_art = module.get_node_or_null("StripArt")
	if strip_art is CanvasItem:
		strip_art.visible = not has_balcony
	if not has_balcony:
		return
	for c in module.get_children():
		if c is Marker2D and bool(c.get_meta("balcony_strip", false)):
			module.remove_child(c)
			c.free()


## A flat that was barricaded and dealt no gear puts one piece in one of its nodes. Decided once, on the first visit, and kept (`WorldState.flat_stock`).
func _stock_barricaded_flat(nodes: Array, gear_held: int) -> void:
	if WorldState.door_loot_tier(apartment_id) != "barricaded" \
			or WorldState.is_apartment_charred(int(apartment_id.left(apartment_id.length() - 2)), int(apartment_id.right(2))):
		return
	var had: Array = WorldState.flat_stock.get(apartment_id, [])
	if not had.is_empty() and not WorldState.is_anchor_searched(apartment_id, str(had[0])) and not nodes.any(func(n): return str(n["anchor"]) == str(had[0])):
		WorldState.flat_stock.erase(apartment_id)             # never claimed, and a rest re-laid the rooms without that node: it lies somewhere else now
	if not WorldState.flat_stock.has(apartment_id):
		var able: Array = nodes.filter(func(n): return not n["gear"].is_empty() and not n["searched"])
		var chosen: Array = []
		if gear_held == 0 and not able.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(WorldState.master_seed) + "stock" + apartment_id)
			var pick: Dictionary = able[rng.randi() % able.size()]
			chosen = [str(pick["anchor"]), str(pick["gear"][rng.randi() % pick["gear"].size()])]
		WorldState.flat_stock[apartment_id] = chosen
	var kept: Array = WorldState.flat_stock[apartment_id]
	for n in nodes:
		if not kept.is_empty() and str(n["anchor"]) == str(kept[0]) and not n["searched"]:
			WorldState.anchor_amounts.erase(apartment_id + ":" + str(kept[0]))         # (the node may have been dealt a scrap bag)
			WorldState.set_anchor_item(apartment_id, str(kept[0]), str(kept[1]))


## THE FIRST WEAPON (owner 2026-12-26, a playtest: a new character "kept dying on 30 and 29"; measured, six buildings in ten had no weapon behind an open door on floor 30, and what there was
## had gone to the character before). Every character after the tutorial finds one plain weapon in one of floor 30's open flats: somebody has been in since. Decided once a run, kept in
## `WorldState.flat_stock` (saved), laid even in a spot already searched; once taken it is gone.
func _arm_opening_flat(nodes: Array) -> void:
	if WorldState.opening_arm_flat() != apartment_id or nodes.is_empty():
		return
	var key := "arm:%d" % WorldState.current_run
	var had: Array = WorldState.flat_stock.get(key, [])
	if had.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(WorldState.master_seed) + key)
		var fresh: Array = nodes.filter(func(n): return not n["searched"])
		var spot: Dictionary = (fresh if not fresh.is_empty() else nodes)[rng.randi() % (fresh.size() if not fresh.is_empty() else nodes.size())]
		had = [str(spot["anchor"]), WorldState.OPENING_ARMS[rng.randi() % WorldState.OPENING_ARMS.size()]]
		WorldState.flat_stock[key] = had
		WorldState.searched_anchors.erase(apartment_id + ":" + had[0])
	if WorldState.is_anchor_searched(apartment_id, str(had[0])):
		return
	for n in nodes:
		if str(n["anchor"]) == str(had[0]):
			WorldState.clear_anchor_item(apartment_id, had[0])
			WorldState.set_anchor_item(apartment_id, had[0], str(had[1]))
			if n["node"] != null and is_instance_valid(n["node"]):
				n["node"].visible = true
				n["node"].set_process(true)


func _after_modules_ready() -> void:
	# Room tutorial hints: place BloodText nodes (scenes/blood_text.tscn) into
	# the Tutorial room modules in the editor — those modules only load on the
	# first run, so they're first-run-gated automatically. Any tagged
	# "tutorial_blood" here is hidden on later runs to be safe.
	if not WorldState.is_first_run:
		for hint in get_tree().get_nodes_in_group("tutorial_blood"):
			hint.visible = false

	var is_paradise = WorldState.is_paradise_apartment(apartment_id)
	var interactable_script = load("res://scripts/interactable.gd")

	# First-run tutorial apartments are FULLY scripted — a fixed set of clean
	# nodes, no random seeding, no repeats/extra "nothing found". Skip the normal
	# per-anchor loop for them; _setup_tutorial() (3003 encounter) and
	# _setup_tutorial_room() (3002/3004/3005) place exactly what's specified.
	var tutorial_apartment = WorldState.is_first_run and apartment_id in ["3002", "3003", "3004", "3005"]

	var stock_nodes: Array = []  # every ordinary node, for `_stock_barricaded_flat`
	var gear_held := 0          # gear pieces this FLAT has handed out so far, across its modules (loot by depth: a cap per flat up top)
	for module in (get_tree().get_nodes_in_group("room_module") if not tutorial_apartment else []):
		var room_type = ""
		for rt in MODULE_SCENES.keys():
			if module.get_node_or_null("ColorRect") != null:
				var label = module.get_node_or_null("ColorRect/Label")
				if label and label.text.to_lower().replace(" ", "_") == rt:
					room_type = rt
					break

		var all_anchors = []
		for child in module.get_children():
			if child is Marker2D:
				all_anchors.append(child)

		var anchor_rng = RandomNumberGenerator.new()
		anchor_rng.seed = hash(str(WorldState.master_seed) + apartment_id + room_type)
		for i in range(all_anchors.size() - 1, 0, -1):
			var j = anchor_rng.randi() % (i + 1)
			var temp = all_anchors[i]
			all_anchors[i] = all_anchors[j]
			all_anchors[j] = temp

		var range_data = ANCHOR_RANGES.get(room_type, [2, all_anchors.size()])
		var min_active = range_data[0]
		var max_active = min(range_data[1], all_anchors.size())
		var active_count = min_active + (anchor_rng.randi() % (max_active - min_active + 1))
		var active_anchors = all_anchors.slice(0, active_count)

		var apt_rng_items = RandomNumberGenerator.new()
		apt_rng_items.seed = hash(str(WorldState.master_seed) + "items" + apartment_id)

		# Per-apartment loot modifiers, computed once.
		# High enemy density burns through weapons and ammo, so bias the item pool
		# toward combat gear and thin out junk. tier 0 = quiet, 1-3 = denser.
		var zcount = WorldState.get_apartment_zombie_count(apartment_id)
		var density_tier = 0
		if zcount >= 10:
			density_tier = 3
		elif zcount >= 3:
			density_tier = 2
		elif zcount >= 1:
			density_tier = 1

		for anchor in active_anchors:
			anchor.set_script(interactable_script)
			anchor.apartment_id = apartment_id
			anchor._ready()

			# Determine spawn chance based on room type and door state
			var spawn_chance: float
			var key_opened = WorldState.was_key_opened(apartment_id)
			if key_opened:
				spawn_chance = 0.60  # Key-opened doors: best loot
			elif is_paradise:
				spawn_chance = 0.70
			else:
				match WorldState.current_run:
					1: spawn_chance = 0.40
					2: spawn_chance = 0.33
					3: spawn_chance = 0.27
					_: spawn_chance = 0.33
				if not tutorial_apartment:
					# LOOT BY DEPTH (WorldState): the top floors pay less than the basement (owner round 45)
					spawn_chance *= WorldState.loot_chance_scale(int(apartment_id.left(apartment_id.length() - 2)))

			spawn_chance = maxf(spawn_chance, WorldState.door_loot(apartment_id, "chance"))      # a door that had to be broken is worth it (WorldState.DOOR_LOOT)
			spawn_chance = min(spawn_chance + WorldState.get_scavenge_bonus(), 0.95)

			# A CHARRED apartment is a burnt-out husk — nothing left to scavenge. Zero
			# the chance (the anchor still consumes its RNG draw so the seeded sequence
			# stays identical for un-charred re-entries).
			var _fnum := int(apartment_id.left(apartment_id.length() - 2))
			var _anum := int(apartment_id.substr(apartment_id.length() - 2))
			if WorldState.is_apartment_charred(_fnum, _anum):
				spawn_chance = 0.0

			# An anchor the player has already searched is settled — its item state
			# is whatever they left it as. We must NOT re-roll it (that's the dupe
			# exploit) and must NOT re-enable it via set_process if _ready() hid it.
			# But the seeded RNG sequence has to stay identical across re-entries, so
			# we still consume the exact same draws this anchor would have consumed,
			# then discard the result.
			var already_searched = WorldState.is_anchor_searched(apartment_id, anchor.name)

			# A node that was searched but NOT emptied (the player left the item) is still a live node: only
			# one `_ready()` hid (nothing left) stays dark. `set_script` alone does not start `_process`, so
			# without this a node you had left something in went inert on re-entry (found by the descent bot).
			if not already_searched or anchor.visible:
				anchor.set_process(true)

			var passed_spawn_roll = apt_rng_items.randf() <= spawn_chance

			# SCRAP (docs/SCRAP_UPGRADES.md): a charred ruin's anchors hold salvage instead of loot;
			# an ordinary empty anchor occasionally does. Own RNG — the loot sequence is untouched.
			if not passed_spawn_roll and not already_searched and not tutorial_apartment:
				var bag := WorldState.scrap_bag_for_anchor(apartment_id, anchor.name,
					WorldState.is_apartment_charred(_fnum, _anum))
				if bag > 0:
					WorldState.set_anchor_item(apartment_id, anchor.name, "037")
					WorldState.set_anchor_amount(apartment_id, anchor.name, bag)

			# A BURNT-OUT flat (owner round 34): only its salvage is left, and you can SEE it — a scrap node says what
			# it is on approach and is taken at once (no search); a node with nothing is simply gone, not a search to waste.
			if WorldState.is_apartment_charred(_fnum, _anum) and not already_searched and not tutorial_apartment:
				if WorldState.get_anchor_item(apartment_id, anchor.name) == "037":
					anchor.set_meta("ruin_scrap", true)
				else:
					anchor.visible = false
					anchor.set_process(false)

			# Check if this anchor should spawn a key instead of a regular item
			var floor_num = int(apartment_id.left(apartment_id.length() - 2))
			if WorldState.should_anchor_spawn_key(apartment_id, anchor.name):
				var key_target = WorldState.get_key_target_for_anchor(floor_num, anchor.name)
				if passed_spawn_roll and not already_searched:
					WorldState.set_anchor_key(apartment_id, anchor.name, key_target)
			else:
				var valid_items = WorldState.get_items_for_anchor_weighted(anchor.name, apartment_id, density_tier, room_type)
				if valid_items.is_empty():
					continue
				var item_id = valid_items[apt_rng_items.randi() % valid_items.size()]
				# One flat only hands out so much gear on the upper floors (WorldState.loot_gear_cap): past the cap a
				# gear roll becomes a plain find. Counted on nodes that actually hold something; the extra draw happens
				# only past the cap, so the sequence is the same on every visit.
				if not tutorial_apartment and WorldState.is_gear_item(item_id):
					if gear_held >= WorldState.loot_gear_cap(_fnum) + int(WorldState.door_loot(apartment_id, "cap")):
						var plain: Array = valid_items.filter(func(i): return not WorldState.is_gear_item(i))
						if not plain.is_empty():
							item_id = plain[apt_rng_items.randi() % plain.size()]
					elif passed_spawn_roll:
						gear_held += 1
				if passed_spawn_roll and not already_searched:
					WorldState.set_anchor_item(apartment_id, anchor.name, item_id)
				if str(anchor.name) != WorldState.GUN_CABINET_ANCHOR:              # (the cabinet is locked and lays its own gun after this: a guaranteed piece put there was lost)
					stock_nodes.append({"anchor": anchor.name, "node": anchor, "gear": valid_items.filter(func(i): return WorldState.is_gear_item(i)), "searched": already_searched})

	if not tutorial_apartment:
		_stock_barricaded_flat(stock_nodes, gear_held)
		_arm_opening_flat(stock_nodes)

	# Gun/bullet pairing (balance): an apartment that rolled a Gun gets a 40%
	# seeded chance to convert one junk anchor into Bullets, so finding the
	# weapon usually means the means to feed it isn't far away.
	_pair_bullets_with_gun(apartment_id)
	QuestLift.lay(apartment_id, stock_nodes)      # (quest 004)
	if SurvivorWord.lay(apartment_id, stock_nodes) > 0:
		HUD.show_feedback("This is the flat they told you about.")
	# The GUN CABINET (living room E): always a live node, holding its Lv3 gun until taken (or
	# until someone else broke in first, runs 2/3). Its lock + the key's carrier: WorldState.
	if not tutorial_apartment:
		_setup_gun_cabinet(interactable_script)
		_setup_dead_bodies(interactable_script)

	# Tutorial rooms: 3003 = the scripted encounter (3 hidden nodes); 3002/3004/
	# 3005 = a fixed clean set of nodes (exact items/amounts, no repeats).
	if tutorial_apartment:
		if apartment_id == "3003":
			_setup_tutorial()
		else:
			_setup_tutorial_room(apartment_id)

	# 3002 is the tutorial's reward room — first entry is also the EARLIEST
	# place descent gets mentioned (never inside 3003).
	if WorldState.is_first_run and apartment_id == "3002":
		TutorialManager.say_once("3002_entry", TutorialManager.LINES["3002_entry"])

	# First floor-29 apartment on a tutorial run: guarantee a melee weapon so
	# the player is armed again after the club's gone (once only).
	if WorldState.is_first_run and WorldState.current_floor == 29 \
			and not WorldState.tutorial_f29_weapon_granted:
		_seed_tutorial_f29_weapon()

	# The rest waits one frame (the anchors are only scripted by then). A one-shot CONNECTION, not `await`: a
	# coroutine still pending when its flat is freed leaks its stack and the scripts it holds ("resources still
	# in use at exit" — every test that freed a flat inside its first frame printed it); a connection dies with the room.
	get_tree().process_frame.connect(_build_modules_after_frame, CONNECT_ONE_SHOT)


## What `_build_modules` leaves for one frame later: collect the live anchors, then lay the dead, the drops and the player's own body.
func _build_modules_after_frame() -> void:
	WorldState.interaction_handled = false

	for module in get_tree().get_nodes_in_group("room_module"):
		for anchor in module.get_children():
			if anchor.has_method("try_interact") and anchor.visible:
				interactables.append(anchor)
	_build_back_plane_spots()

	_spawn_corpses(WorldState.current_floor, WorldState.current_apartment_id)
	CorpseDepth.ensure(self)              # the dead draw in front of whoever stands level with them (owner round 48h)
	_spawn_world_drops(WorldState.current_floor)
	# A character who died INSIDE this apartment leaves a recoverable body here (step 7).
	WorldState.spawn_player_corpse_into(self, WorldState.current_floor,
		_own_scene_path(), WorldState.current_apartment_id)


func _cabinet_module() -> Node:
	for m in get_children():
		if m.is_in_group("room_module") and m.get_node_or_null(WorldState.GUN_CABINET_ANCHOR) != null:
			return m
	return null


# The cabinet's look (locked / open / smashed, full or empty), laid over the module's art. Live
# rooms and balcony-pan backdrops alike.
func _add_gun_cabinet_art() -> void:
	var m := _cabinet_module()
	if m == null or WorldState.gun_cabinet_state(apartment_id) == "none":
		return
	var art = load("res://scripts/gun_cabinet_art.gd").new()
	art.name = "GunCabinetArt"
	art.apartment_id = apartment_id
	m.add_child(art)
	var base = m.get_node_or_null("Art")
	if base != null:
		m.move_child(art, base.get_index() + 1)
	art.refresh()


func _setup_gun_cabinet(interactable_script) -> void:
	var state := WorldState.gun_cabinet_state(apartment_id)
	var m := _cabinet_module()
	if state == "none" or m == null:
		return
	var anchor = m.get_node_or_null(WorldState.GUN_CABINET_ANCHOR)
	if not anchor.has_method("try_interact"):
		anchor.set_script(interactable_script)
		anchor.apartment_id = apartment_id
		anchor._ready()
	if WorldState.gun_cabinet_holds_weapon(apartment_id):
		WorldState.set_anchor_item(apartment_id, anchor.name, WorldState.CABINET_WEAPON)
		anchor.visible = true
		anchor.set_process(true)
	elif WorldState.get_anchor_item(apartment_id, anchor.name) == WorldState.CABINET_WEAPON:
		# Someone got there first: the gun's gone — sometimes they dropped a few rounds.
		WorldState.clear_anchor_item(apartment_id, anchor.name)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(WorldState.master_seed) + "cabinetremnant" + apartment_id)
		if rng.randf() < 0.4 and not WorldState.gun_cabinets.get(apartment_id, {}).get("taken", false):
			WorldState.set_anchor_item(apartment_id, anchor.name, "016")
	_add_gun_cabinet_art()


func _setup_dead_bodies(interactable_script) -> void:
	# The dead can be searched (owner round 21c — "they might not have anything on them, and the player
	# can be disgusted with themselves… but it can be an option"): one node on each body the art drew,
	# its pockets seeded by WorldState.dead_body_loot (often nothing).
	for d in _dead_spots:
		var module = d["module"]
		if not is_instance_valid(module) or module.get_node_or_null(str(d["name"])) != null:
			continue
		var anchor := Marker2D.new()
		anchor.name = str(d["name"])
		anchor.position = d["pos"]
		anchor.set_meta("dead_body", true)
		anchor.z_index = CorpseDepth.Z + 1          # over the body (z 2): a body in front of the player must not hide its own search star
		module.add_child(anchor)
		anchor.set_script(interactable_script)
		anchor.apartment_id = apartment_id
		if not WorldState.is_anchor_searched(apartment_id, anchor.name):
			var loot: Dictionary = WorldState.dead_body_loot(apartment_id, anchor.name)
			if str(loot.get("item", "")) != "":
				WorldState.set_anchor_item(apartment_id, anchor.name, str(loot["item"]))
		anchor._ready()
		if not WorldState.is_anchor_searched(apartment_id, anchor.name) or anchor.visible:
			anchor.set_process(true)           # (a searched body that still holds something stays searchable)


func _build_back_plane_spots() -> void:
	# One BACK-PLANE spot (back_plane_spot.gd) per cluster of set-back scavenge nodes that spawned
	# this seed — nodes flagged `back_plane` in their module scene (the bookshelf, the drawers).
	# Nodes of one module within BACK_SPOT_CLUSTER px of each other share a spot (both bookshelf
	# nodes → one step up, pick either up there). No flagged node spawned → no spot.
	var by_module := {}
	for a in interactables:
		if not is_instance_valid(a) or not a.visible or not a.has_meta("back_plane") or not bool(a.get_meta("back_plane")):
			continue
		var m = a.get_parent()
		if not by_module.has(m):
			by_module[m] = []
		by_module[m].append(a)
	var plane_feet: float = ROOM_FEET_Y - BACK_PLANE_RISE
	# The sprite shrinks by the room's own perspective between the walking line and the plane.
	var mw = load("res://scripts/module_walls.gd")
	var plane_scale: float = mw._s_for_floor(plane_feet) / mw._s_for_floor(ROOM_FEET_Y)
	for m in by_module:
		var nodes: Array = by_module[m]
		nodes.sort_custom(func(p, q): return p.global_position.x < q.global_position.x)
		var pts: Array = []
		for a in nodes:
			pts.append(a.global_position)
		for group in back_spot_groups(pts):
			var cluster: Array = []
			for i in group:
				cluster.append(nodes[i])
			_add_back_spot(cluster, plane_feet, plane_scale)
		_lay_lanes(m, nodes)


const LANE_BODY := 8.0              # half a body, kept clear of what stands out on the floor
const LANE_STANDS_PROUD := 2.0       # px a piece must stand nearer than the lane's own feet to be in the way of it
const LANE_WALL := 18.0             # px a lane keeps from its room's two walls
const LANE_PAST := 72.0             # in a PAINTED room nobody knows what stands forward of the wall: a lane runs this far past its outermost spot (the next cupboard along) and no further


## THE LANE along the wall behind a room's set-back spots (round 87). In a room laid out piece by piece it runs from wall to wall, broken only by what stands out on the floor (a table, a bath).
func _lay_lanes(m: Node2D, nodes: Array) -> void:
	var spots: Array = []
	for a in nodes:
		if a.back_spot != null and not a.back_spot in spots:
			spots.append(a.back_spot)
	var left: float = m.global_position.x + LANE_WALL
	var right: float = m.global_position.x + float(MODULE_WIDTH) - LANE_WALL
	if spots.is_empty():
		return
	var planned := false
	var solid: Array = []
	for s in m.get_children():
		if s is Sprite2D and s.has_meta("furniture"):
			planned = true
			if String(s.get_meta("plane", "")) in ["front", "floor"] and s.texture != null and s.global_position.y + s.texture.get_height() > spots[0].global_position.y + LANE_STANDS_PROUD:
				solid.append(Vector2(s.global_position.x, s.global_position.x + s.texture.get_width()))
	for spot in spots:
		var x: float = spot.global_position.x
		var lo: float = left if planned else maxf(left, x - spot.half_span - LANE_PAST)
		var hi: float = right if planned else minf(right, x + spot.half_span + LANE_PAST)
		for b in solid:
			if b.y <= x:
				lo = maxf(lo, b.y + LANE_BODY)
			elif b.x >= x:
				hi = minf(hi, b.x - LANE_BODY)
		spot.lane = Vector2(minf(lo, x - spot.half_span), maxf(hi, x + spot.half_span))
	# spots whose lanes meet are one lane
	for i in range(1, spots.size()):
		var p = spots[i - 1]
		var q = spots[i]
		if p.lane.y >= q.lane.x:
			var both := Vector2(minf(p.lane.x, q.lane.x), maxf(p.lane.y, q.lane.y))
			var all: Array = p.lane_spots + q.lane_spots
			for s in all:
				s.lane = both
				s.lane_spots = all


## Which set-back nodes share a back-plane spot. `points` are the nodes' GLOBAL positions, sorted by x; returns groups of indices. A node joins the previous group when it is within BACK_SPOT_CLUSTER of the
## previous node AND every node of the group is still within BACK_SPOT_REACH of the group's centre — the player stands at the centre (up on the plane), and a node further than Interactable.INTERACT_DISTANCE
## (50) from them could never be searched. (Chains of pieces laid by the furniture planner can run wider than a hand-drawn module's one bookshelf.)
const BACK_SPOT_REACH := 44.0


static func back_spot_groups(points: Array) -> Array:
	var origin_y: float = ROOM_FEET_Y - 33.0 - BACK_PLANE_RISE          # the player's origin while stepped up (feet − 33, up the plane's rise)
	var groups: Array = []
	var cur: Array = []
	for i in range(points.size()):
		var join := false
		if not cur.is_empty() and float(points[i].x) - float(points[cur[cur.size() - 1]].x) <= BACK_SPOT_CLUSTER:
			var test: Array = cur.duplicate()
			test.append(i)
			var cx := 0.0
			for k in test:
				cx += float(points[k].x)
			cx /= float(test.size())
			join = true
			for k in test:
				if Vector2(float(points[k].x) - cx, float(points[k].y) - origin_y).length() > BACK_SPOT_REACH:
					join = false
					break
		if join:
			cur.append(i)
		else:
			if not cur.is_empty():
				groups.append(cur)
			cur = [i]
	if not cur.is_empty():
		groups.append(cur)
	return groups


func _add_back_spot(nodes: Array, plane_feet: float, plane_scale: float) -> void:
	var cx := 0.0
	for a in nodes:
		cx += a.global_position.x
	cx /= float(nodes.size())
	# The room root's origin in the world (it isn't a Node2D): a module's global minus local position.
	var module: Node2D = nodes[0].get_parent()
	var origin: Vector2 = module.global_position - module.position
	var spot = load("res://scripts/back_plane_spot.gd").new()
	spot.position = Vector2(cx - origin.x, plane_feet)
	add_child(spot)
	spot.setup(nodes, BACK_PLANE_RISE, plane_scale)


func _all_controls(node: Node) -> Array:
	var out: Array = []
	if node is Control:
		out.append(node)
	for child in node.get_children():
		out.append_array(_all_controls(child))
	return out


func _spawn_tutorial_zombie(entrance_side: String) -> Node:
	# One guaranteed zombie at the BACK of 3003 (far from the entrance), unless
	# already killed. Fixed spawn_key so leaving and returning doesn't respawn
	# it. Scripted: frozen until the player draws near, slow once released,
	# 2-hit kill, and it yields the 3002 key on death.
	var key = "3003:tutorial"
	if WorldState.killed_zombies.has(key):
		return null
	var zombie = preload("res://scenes/enemy_zombie_standard.tscn").instantiate()
	# Almost at the back wall (the far wall from the entrance door).
	var back_x = (_right_x() - 38.0) if entrance_side == "left" else 155.0
	zombie.global_position = Vector2(back_x, 321)
	zombie.spawn_key = key
	zombie.tutorial_scripted = true
	zombie.tutorial_frozen = true
	zombie.tutorial_mercy = true
	zombie.drops_key = true
	zombie.key_target_apartment = "3002"
	var saved_pos: bool = WorldState.zombie_positions.has(key)
	if saved_pos:
		var saved = WorldState.zombie_positions[key]
		zombie.global_position = Vector2(saved["x"], saved["y"])
	else:
		# First time in: she is a BODY on the floor — one of the flat's dead — head toward the room. A little way in from the
		# back wall (not against it): up against the wall she sat at the very edge of the screen, behind the HUD portrait.
		var lie_x: float = back_x + (-TUT_BODY_INSET if back_x > _flat_mid() else TUT_BODY_INSET)
		zombie.global_position = Vector2(lie_x, ROOM_STD_ORIGIN_Y)
	add_child(zombie)
	if saved_pos:
		# She was already up when the player last left: stand her at the back facing the wall, frozen, as before.
		zombie.animated_sprite.flip_h = entrance_side != "left"
	else:
		zombie.riser_scripted = true
		var head_dir: float = -1.0 if back_x > _flat_mid() else 1.0
		zombie.start_riser(head_dir, str(WorldState.master_seed) + key, 0.0)
	return zombie


func _setup_tutorial() -> void:
	# Place the three scripted nodes on real furniture anchors — junk, bandages,
	# golf club — hidden until the reveal beat. If the neighbour is already dead
	# (a return visit), skip the choreography and just expose whatever's left.
	var interactable_script = load("res://scripts/interactable.gd")
	var already_cleared = WorldState.killed_zombies.has("3003:tutorial")

	# Placement is SPATIAL, not furniture-flavoured: the player retreats from
	# the encounter at the back toward the entrance, so the nodes line up along
	# that path — junk (025, the panicked wasted search) is met first, then
	# bandages (006) mid-apartment, then the golf club (012) nearest the
	# entrance. Interior spans x 113..(right wall, 833 at 240 px a module); targets mirror for a right-side
	# entrance (x' = left + right wall - x, `_mirror_x`). The spread also sets the pacing: three 3s
	# searches + walking against the neighbour's post-push shamble.
	var entrance_side = WorldState.get_entrance_side(apartment_id)
	var wants = [
		{"tag": "025", "x": _along(690.0)},
		{"tag": "006", "x": _along(480.0)},
		{"tag": "012", "x": _along(300.0)},
	]
	var anchors: Array = []
	for module in get_tree().get_nodes_in_group("room_module"):
		for child in module.get_children():
			if child is Marker2D:
				anchors.append(child)

	for want in wants:
		var target_x: float = want["x"] if entrance_side == "left" else _mirror_x(want["x"])
		var chosen: Node = _pick_anchor(anchors, target_x)
		if chosen != null:
			# With only pockets (2 slots) the panicked search must not eat one: the magazine becomes an
			# EMPTY search (the wasted time is the lesson), so the pockets are bandages + the club — and the
			# neighbour's key is what overflows them.
			var tag: String = want["tag"]
			if tag == "025" and WorldState.packless_rule:
				tag = ""
			_place_tutorial_item(chosen, tag, interactable_script, not already_cleared)

	if already_cleared:
		tut_step = TutStep.DONE
	else:
		tut_step = TutStep.INTRO


func _pick_anchor(anchors: Array, target_x: float) -> Node:
	# The free anchor closest to the target x — real furniture, controlled
	# geometry.
	var best: Node = null
	var best_dist := INF
	for anchor in anchors:
		if anchor.get_meta("tutorial_used", false):
			continue
		var d: float = absf(anchor.global_position.x - target_x)
		if d < best_dist:
			best_dist = d
			best = anchor
	return best


func _place_tutorial_item(anchor: Node, tag: String, interactable_script, hidden: bool) -> void:
	if anchor.get_script() == null:
		anchor.set_script(interactable_script)
		anchor.apartment_id = "3003"
		anchor._ready()
	anchor.set_meta("tutorial_used", true)
	anchor.set_meta("tutorial_tag", tag)
	WorldState.set_anchor_item("3003", anchor.name, tag)
	tut_nodes.append(anchor)
	if hidden:
		# Hidden until the scripted reveal: no orb, not searchable, not collected
		# into `interactables` yet.
		anchor.visible = false
		anchor.set_process(false)
	else:
		anchor.visible = true
		anchor.set_process(true)
		interactables.append(anchor)


# Exact node contents for the controlled tutorial rooms (first run only). Each
# entry is one clean node; "" = a "nothing found" node. `amount` pins the
# pickup count for cash (033) / bullets (016). Only these nodes are active in
# the room — every other anchor stays off. (3003 is separate — the encounter.)
const TUT_ROOM_NODES = {
	"3002": [
		{"item": "011"},                 # Ice Pack
		{"item": "033", "amount": 10},   # Cash x10
		{"item": "032"},                 # Broken Umbrella (swapped out of 3004)
		{"item": "006"},                 # Bandages
	],
	"3004": [
		{"item": ""},                    # nothing found
		{"item": ""},                    # nothing found
		{"item": "033", "amount": 8},    # Cash x8
		{"item": "033", "amount": 4},    # Cash x4
		{"item": "034"},                 # Screwdriver — a FORCE-only reward for
		#                                  taking the barricade room; NOT in 3002
		#                                  (would let the key room defeat the
		#                                  force-vs-fight choice).
	],
	"3005": [
		{"item": "016", "amount": 8},    # Bullets x8
		{"item": "016", "amount": 3},    # Bullets x3
		{"item": ""},                    # nothing found
		{"item": ""},                    # nothing found
		{"item": "006"},                 # Bandages
	],
}


func _setup_tutorial_room(apt: String) -> void:
	# Activate exactly the specified nodes (in stable anchor order) and seed
	# their fixed contents. Leaves every other anchor OFF. Items the player has
	# already taken aren't re-seeded (re-entry safe).
	var spec: Array = TUT_ROOM_NODES.get(apt, [])
	if spec.is_empty():
		return
	var interactable_script = load("res://scripts/interactable.gd")
	var anchors: Array = []
	for module in get_tree().get_nodes_in_group("room_module"):
		for child in module.get_children():
			if child is Marker2D:
				anchors.append(child)
	for i in range(min(spec.size(), anchors.size())):
		var anchor = anchors[i]
		var entry: Dictionary = spec[i]
		if anchor.get_script() == null:
			anchor.set_script(interactable_script)
			anchor.apartment_id = apt
			anchor._ready()
		anchor.visible = true
		anchor.set_process(true)
		# (the post-await collection loop adds visible+scripted anchors to
		# `interactables`, so don't append here — would duplicate.)
		# Seed contents once (don't re-add something already taken).
		if not WorldState.is_anchor_searched(apt, anchor.name):
			WorldState.set_anchor_item(apt, anchor.name, entry["item"])
			if entry.has("amount"):
				WorldState.set_anchor_amount(apt, anchor.name, int(entry["amount"]))


func _seed_tutorial_f29_weapon() -> void:
	# Guarantee a melee weapon in the FIRST floor-29 apartment of a tutorial
	# run (post-tutorial kindness — the player just lost/broke the club). Seeded
	# pick from a small pool; sets the once-only flag.
	var pool = ["002", "013", "014", "017"]  # hammer / cricket / baseball / alu bat
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "f29weapon")
	var weapon_id = pool[rng.randi() % pool.size()]
	for module in get_tree().get_nodes_in_group("room_module"):
		for anchor in module.get_children():
			if anchor is Marker2D and anchor.get_script() != null and anchor.visible:
				WorldState.set_anchor_item(apartment_id, anchor.name, weapon_id)
				WorldState.tutorial_f29_weapon_granted = true
				return


func _reveal_tutorial_nodes() -> void:
	for anchor in tut_nodes:
		if not is_instance_valid(anchor):
			continue
		anchor.visible = true
		anchor.always_glow = true               # seen from right across the flat while searching: "glowing spots" has to be true from where the player stands
		anchor.set_process(true)
		if not interactables.has(anchor):
			interactables.append(anchor)


# --- 3003 scripted state machine ------------------------------------------
# Poll-driven (runs even in combat mode); paused teaching beats hand off to
# TutorialManager, which resumes into the _on_tut_* callbacks below.

func _tutorial_process(delta: float) -> void:
	if tut_step < 0 or tut_step == TutStep.DONE:
		return
	var player = get_node_or_null("Player")
	if tut_step == TutStep.HEAL:
		# Patched up (or the bandages are gone): on to the key.
		if WorldState.player_health <= 0 or WorldState.player_health < _tut_heal_from or not _tut_player_has("006"):
			_tut_equip("012")
			tut_step = TutStep.KEY
		return
	if tut_step == TutStep.KEY:
		# The realisation waits until the key is in their hand: it points at 3002, NOT at descending (that talk comes later, in 3002 / at the stairs).
		if _tut_has_key("3002"):
			tut_step = TutStep.DONE
			TutorialManager.say(TutorialManager.LINES["3003_key"])
		return
	if player == null or tut_zombie == null or not is_instance_valid(tut_zombie):
		return
	var dist = player.global_position.distance_to(tut_zombie.global_position)
	match tut_step:
		TutStep.WAKE:
			pass            # the scripted scene (_tut_wake_scene) owns the player and the neighbour until it hands back
		TutStep.INTRO:
			if tut_zombie.riser_scripted and tut_zombie.riser_phase == "lying":
				# The curiosity line, as before, on the way further into the room (she is a body on the floor now, so no turn / release).
				if dist <= TUT_SEE_RANGE and not _tut_curiosity_said:
					_tut_curiosity_said = true
					TutorialManager.say(TutorialManager.LINES["3003_curiosity"])
				# THE WAKE-UP: she lies on the floor. Get close and the scene takes over (the player is held for it).
				if dist <= TUT_WAKE_RANGE and _tut_can_start_wake(player):
					_tut_wake_scene(player)
				return
			# (A neighbour who was already up when you left: curiosity on approach, then she stirs and closes in.)
			if dist <= TUT_SEE_RANGE:
				TutorialManager.say(TutorialManager.LINES["3003_curiosity"])
				tut_zombie.tutorial_release()
				tut_step = TutStep.APPROACH
		TutStep.APPROACH:
			if tut_zombie.is_dead:
				_tut_after_kill()
				return
			# First lunge: a scripted bite, then pause and teach the push.
			if absf(player.global_position.x - tut_zombie.global_position.x) <= tut_zombie._attack_reach() + TUT_LUNGE_SLACK:
				tut_step = TutStep.PUSH
				if WorldState.is_scavenge_mode:
					# A shove is a combat move: a player who tapped a node on the way in is still SCAVENGING, and the
					# beat below would teach a move the game then refuses. Draw them back to combat first.
					WorldState.is_scavenge_mode = false
					HUD.update_mode_indicator()
				EnemyVoice.say(tut_zombie, "strike")
				if player.has_method("receive_hit") and player.receive_hit(1):
					EnemyVoice.blow(player)
				TutorialManager.prompt(TutorialManager.LINES["3003_push"], "push", _on_tut_push, "", true, "shove")
		TutStep.SCAVENGE:
			if tut_zombie.is_dead:
				_tut_after_kill()
				return
			# Grabbing the club ends the frantic search and cues the fight.
			if _tut_player_has("012"):
				tut_step = TutStep.COMBAT
				_tut_set_club_durability()
				_tut_equip("012")
				tut_zombie.tutorial_frozen = false
				TutorialManager.prompt(TutorialManager.LINES["3003_combat"], "interact", _on_tut_combat)
				return
			_tut_pressure(player, delta)
		TutStep.COMBAT:
			if tut_zombie.is_dead:
				_tut_after_kill()


var _tut_curiosity_said: bool = false
const TUT_HOLD_TIME := 10.0        # seconds the neighbour hangs back after a shove unless a spot is searched sooner
const TUT_MERCY_HEALTH := 2        # HealthState (2 = Injured): from here on being caught during the search costs a shove, not health
var _tut_hold_left: float = 0.0
var _tut_seen_searches: int = 0
var _tut_heal_from: int = 0

func _tut_can_start_wake(player: Node) -> bool:
	# Never start the scene over something else that owns the player (a search panel, the pack, a listen, a stance swap).
	return not (player.is_cutscene or player.is_dead or player.is_dying or player.is_listening or player.is_switching_mode or player.is_exhausted \
		or WorldState.loot_open or str(player.pack_phase) != "" or get_tree().paused)


## The scripted wake-up (owner round 36c: "the player gets close and triggers an unstoppable moment where the player is locked
## in place for their dialogue and the animation of the enemy getting up, then it plays as normal"): the player is HELD, faces
## her, says what they see; she twitches, then rises slowly; then the player is handed back and she comes for them (the lunge → shove
## → find-a-weapon beats are unchanged). EVERY exit hands the player back — the neighbour dying / vanishing, the scene leaving the
## tree, a stuck animation (the timeout) — a held player must never be stranded.
func _tut_wake_scene(player: Node) -> void:
	tut_step = TutStep.WAKE
	var z: Node = tut_zombie
	player.hold_for_scene(z.global_position.x, z.global_position.x)
	var ok: bool = await _tut_wait(1.0, z)          # a still beat: the player takes in the body on the floor (no new lines — the
	if ok and is_instance_valid(z) and z.riser_phase == "lying":    # curiosity line already played on the way in)
		z.tutorial_wake()
		var waited := 0.0                            # game time: a line being read stops this clock with the rest of the scene
		var said := false
		while ok and is_instance_valid(z) and z.riser_phase != "" and waited < 9.0:
			if not said and z.riser_phase == "rise":
				said = true                          # the one line of the scene: the name again, as she gets up
				TutorialManager.say(TutorialManager.LINES["3003_name"])
			ok = await _tut_wait(0.1, z)
			waited += 0.1
		if ok and is_instance_valid(z):
			ok = await _tut_wait(0.5, z)
	# hand back — whatever happened
	if is_instance_valid(player):
		player.release_hold()
	if is_instance_valid(z) and z.riser_phase != "":
		z._riser_up()               # a stuck / interrupted rise: she is up now (a body can't be left half-risen)
	if is_inside_tree() and tut_step == TutStep.WAKE:
		tut_step = TutStep.DONE if (not is_instance_valid(z) or z.is_dead) else TutStep.APPROACH


## Wait `secs`; false when the scene should stop (the room left the tree, or the neighbour is gone / dead).
func _tut_wait(secs: float, z: Node) -> bool:
	if not is_inside_tree():
		return false
	await get_tree().create_timer(secs, false).timeout          # (false: it stops while a line is up to be read)
	return is_inside_tree() and is_instance_valid(z) and not z.is_dead


func _tut_after_kill() -> void:
	TutorialManager.say(TutorialManager.LINES["3003_combat_go"])       # (what they have just done, before what to do next)
	# The neighbour is down and her key is on the floor. With only pockets the player is now OVERLOADED:
	# the key won't fit, and the backpack by the entrance is the way out of that (docs/BACKPACK.md).
	if WorldState.packless_rule and not WorldState.has_backpack:
		tut_step = TutStep.PACK
		var line: String = "3003_overloaded" if WorldState.pockets_full() else "3003_backpack"
		TutorialManager.prompt(TutorialManager.LINES[line], "interact", _on_tut_overloaded)
	elif WorldState.packless_rule and not tut_pack_intro_done:
		_tut_pack_intro()          # they grabbed the pack mid-fight: introduce it now, then patch up
	else:
		_tut_heal_prompt()


func _on_tut_overloaded() -> void:
	if tut_pack != null and is_instance_valid(tut_pack):
		tut_pack.highlight = true


func _on_tut_pack_taken() -> void:
	# The pack is on the player's back. If the fight is over the inventory is introduced right away; if
	# they grabbed it mid-fight it waits until the neighbour is down (_tut_after_kill).
	if tut_step == TutStep.PACK:
		_tut_pack_intro()


func _tut_pack_intro() -> void:
	tut_pack_intro_done = true
	TutorialManager.prompt(TutorialManager.LINES["pack_intro"], "interact", _tut_heal_prompt,
		"[{open_pack}] opens your pack")


func _tut_heal_prompt() -> void:
	if WorldState.player_health <= 0 or not _tut_player_has("006"):
		tut_step = TutStep.KEY          # nothing to patch up, or nothing to do it with
		return
	tut_step = TutStep.HEAL
	_tut_heal_from = WorldState.player_health
	_tut_equip("006")                   # in their hand already: one press to learn, not three
	TutorialManager.prompt(TutorialManager.LINES["3003_heal"], "interact", Callable())


func _spawn_tutorial_backpack(entrance_side: String) -> void:
	# The first run's backpack lies just inside 3003's entrance (the neighbour is at the far wall).
	if not WorldState.packless_rule or WorldState.has_backpack:
		return
	var pack = load("res://scripts/backpack_pickup.gd").new()
	var x: float = 235.0 if entrance_side == "left" else _mirror_x(235.0)
	pack.on_taken = _on_tut_pack_taken
	pack.name = "BackpackPickup"
	add_child(pack)
	pack.global_position = Vector2(x, ROOM_FEET_Y)
	tut_pack = pack


func _on_tut_push() -> void:
	# The player pushed: shove the neighbour and give it a long stagger, then
	# pause to send them searching for a weapon.
	var player = get_node_or_null("Player")
	if player != null and player.has_method("_do_push"):
		player._do_push()
	if is_instance_valid(tut_zombie):
		tut_zombie.tutorial_stagger()
	TutorialManager.prompt(TutorialManager.LINES["3003_weapon"], "interact", _on_tut_weapon)


func _on_tut_weapon() -> void:
	# THE STANCE SWITCH is the player's own press (it used to be flipped for them without a word, so they never learnt that it was there): paused, only the switch
	# answers, and the card says what the two stances are for.
	_reveal_tutorial_nodes()
	tut_step = TutStep.SCAVENGE
	_tut_hold(TUT_HOLD_TIME)
	TutorialManager.prompt(TutorialManager.LINES["3003_weapon_go"], "mode_toggle", _tut_stance.bind(true), "", true, "to_scavenge")


## Finish a stance beat: the ordinary switch (its spin and all), or - when something about the body refuses it - the stance itself, so the press always does what the card said.
func _tut_stance(scavenge: bool) -> void:
	var player = get_node_or_null("Player")
	if WorldState.is_scavenge_mode == scavenge:
		return
	if player != null and player.request_mode_toggle():
		return
	WorldState.is_scavenge_mode = scavenge
	HUD.update_mode_indicator()


func _on_tut_combat() -> void:
	# The club is in their hands and she is two hits away: back to the fighting stance, by their own press again.
	if WorldState.is_scavenge_mode:
		TutorialManager.prompt(TutorialManager.LINES["3003_combat_ready"], "mode_toggle", _tut_stance.bind(false), "", true, "to_combat")


## THE PRESSURE while they look for a weapon: she comes on, but the lesson is not a death trap (a first player "almost died because she didn't realise she needed to
## find a weapon"). She hangs back after every shove until a spot has been searched or TUT_HOLD_TIME has gone by, looms without striking while a search is under way, and
## when she does reach them it is one blow (none once they are Injured) and the shove again, never a beating.
func _tut_pressure(player: Node, delta: float) -> void:
	var n: int = _tut_searched_count()
	if n != _tut_seen_searches:
		_tut_seen_searches = n
		_tut_hold_left = 0.0
	_tut_hold_left = maxf(0.0, _tut_hold_left - delta)
	var gap: float = absf(player.global_position.x - tut_zombie.global_position.x)
	var reach: float = tut_zombie._attack_reach() + TUT_LUNGE_SLACK
	tut_zombie.tutorial_frozen = _tut_hold_left > 0.0 or (WorldState.loot_open and gap <= reach + 14.0)
	if gap > reach or tut_zombie.tutorial_frozen or not tut_zombie.state in ["idle", "chase", "attack"]:
		return
	if player.is_cutscene or player.is_dead or player.is_dying or player.is_switching_mode or player.is_pushing:
		return
	EnemyVoice.say(tut_zombie, "strike")
	if WorldState.player_health < TUT_MERCY_HEALTH and player.receive_hit(1):
		EnemyVoice.blow(player)
	TutorialManager.prompt(TutorialManager.LINES["3003_grab"], "push", _on_tut_push_again, "", true, "shove")


func _on_tut_push_again() -> void:
	var player = get_node_or_null("Player")
	if player != null:
		player._do_push()
	if is_instance_valid(tut_zombie):
		tut_zombie.tutorial_stagger()
	_tut_hold(TUT_HOLD_TIME)


func _tut_hold(secs: float) -> void:
	_tut_hold_left = secs
	_tut_seen_searches = _tut_searched_count()


func _tut_searched_count() -> int:
	var n := 0
	for a in tut_nodes:
		if is_instance_valid(a) and WorldState.is_anchor_searched("3003", a.name):
			n += 1
	return n


## The nearest of the three spots still worth going to (not searched yet, or something was left in it).
func _tut_next_spot(player: Node2D) -> Node:
	var best: Node = null
	for a in tut_nodes:
		if not is_instance_valid(a) or not a.visible:
			continue
		if WorldState.is_anchor_searched("3003", a.name) and WorldState.get_anchor_item("3003", a.name) != "012":
			continue
		if best == null or absf(a.global_position.x - player.global_position.x) < absf(best.global_position.x - player.global_position.x):
			best = a
	return best


func _tut_has_key(apt: String) -> bool:
	for inst in WorldState.inventory:
		if inst.get_data().get("is_key", false) and inst.target_apartment == apt:
			return true
	return false


## What the first run's instruction card should say in this flat (TutorialManager.current_task; ids are TutorialCard.TASKS). Worked out from what is true now.
func tutorial_task(player: Node2D) -> Dictionary:
	if apartment_id == "3002":
		# The first flat they search in their own time: the switch once more, now without the game stopping for it.
		for a in interactables:
			if is_instance_valid(a) and WorldState.is_anchor_searched("3002", a.name):
				return {}
		if not WorldState.is_scavenge_mode:
			return {"id": "to_scavenge"}
		var near: Node = null
		for a in interactables:
			if is_instance_valid(a) and a.visible and (near == null or absf(a.global_position.x - player.global_position.x) < absf(near.global_position.x - player.global_position.x)):
				near = a
		return {"id": "search_room", "at": near.global_position + Vector2(0, -16)} if near != null else {}
	if apartment_id != "3003" or tut_step < 0:
		return {}
	match tut_step:
		TutStep.INTRO:
			if is_instance_valid(tut_zombie):
				return {"id": "look", "at": tut_zombie.global_position + Vector2(0, -8)}
		TutStep.SCAVENGE:
			if not WorldState.is_scavenge_mode and not player.is_switching_mode:
				return {"id": "to_scavenge"}
			var spot: Node = _tut_next_spot(player)
			if spot != null:
				return {"id": "search" if spot.is_in_range else "goto_spot", "at": spot.global_position + Vector2(0, -16)}
		TutStep.COMBAT:
			if is_instance_valid(tut_zombie) and not tut_zombie.is_dead:
				if WorldState.is_scavenge_mode and not player.is_switching_mode:
					return {"id": "to_combat"}
				return {"id": "swing", "at": tut_zombie.global_position + Vector2(0, -46)}
		TutStep.PACK:
			if tut_pack != null and is_instance_valid(tut_pack):
				return {"id": "backpack", "at": tut_pack.global_position + Vector2(0, -38)}
		TutStep.HEAL:
			return {"id": "heal"}
		TutStep.KEY:
			for d in get_tree().get_nodes_in_group("world_drop"):
				if is_ancestor_of(d) and str(d.target_apartment) == "3002":
					return {"id": "take_key", "at": d.global_position + Vector2(0, -14)}
		TutStep.DONE:
			return {"id": "leave", "at": Vector2(_exit_door_x, 262.0)}
	return {}


func _tut_player_has(item_id: String) -> bool:
	for instance in WorldState.inventory:
		if instance.item_id == item_id:
			return true
	return false


func _tut_equip(item_id: String) -> void:
	for i in range(WorldState.inventory.size()):
		if WorldState.inventory[i].item_id == item_id:
			HUD.selected_slot = i
			HUD._update_slot_highlights()
			return


func _tut_set_club_durability() -> void:
	for instance in WorldState.inventory:
		if instance.item_id == "012":
			instance.current_durability = TUT_CLUB_DURABILITY
			instance.is_depleted = false
			HUD.refresh_inventory()
			return


const GUN_BULLET_PAIR_CHANCE := 0.55     # a flat holding a gun turns one of its junk finds into bullets this often (round 49f: was 0.40 - "hardly any bullets")


func _pair_bullets_with_gun(apt_id: String) -> void:
	var has_gun = false
	var junk_keys: Array = []
	for key in WorldState.anchor_items:
		if not key.begins_with(apt_id + ":"):
			continue
		var item_id = WorldState.anchor_items[key]
		if item_id == "004":
			has_gun = true
		elif ItemData.get_item(item_id).get("is_junk", false):
			junk_keys.append(key)
	if not has_gun or junk_keys.is_empty():
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "gunpair" + apt_id)
	if rng.randf() < GUN_BULLET_PAIR_CHANCE:
		var target_key = junk_keys[rng.randi() % junk_keys.size()]
		# Only convert anchors the player hasn't already resolved.
		var parts = target_key.split(":")
		if not WorldState.is_anchor_searched(parts[0], parts[1]):
			WorldState.anchor_items[target_key] = "016"


func _populate_passive_backdrop() -> void:
	# BalconyPan scenery: the enemies, corpses and world-drops of the apartment
	# BELOW, so the floor the player is dropping into isn't empty until landing.
	# Floor is derived from the backdrop's own id (not current_floor, which is
	# still the upper floor when this is prefetched on stepping onto the balcony).
	var floor_num = WorldState._apartment_floor(apartment_id)
	if floor_num <= 0:
		return
	# The SAME fire rules the live room applies (a backdrop that disagreed showed a frozen pack
	# that vanished on landing): CHARRED = nobody, BLAZE = 1-2 burnt corpses, a burnt BREACH =
	# its pack burned too (its boss body + key come from the saved records once visited).
	var door_state = WorldState.get_door_state(apartment_id)
	var afs := WorldState.apartment_fire_stage(floor_num, _apt_index())
	if afs == WorldState.FIRE_BLAZE:
		_spawn_burnt_corpses(1 + (hash(apartment_id) % 2))
	elif afs == WorldState.FIRE_CHARRED:
		pass
	elif door_state == WorldState.DoorState.BREACHED and QuestBreach.holds(apartment_id):
		QuestBreach.populate(self, apartment_id, WorldState.get_entrance_side(apartment_id), true)
	elif door_state == WorldState.DoorState.BREACHED:
		_lay_breach_body()
		_spawn_passive_enemies(floor_num, true)
	else:
		_spawn_passive_enemies(floor_num, false)
		_spawn_riser(true)
	_spawn_corpses(floor_num, apartment_id)
	_spawn_world_drops(floor_num, apartment_id)
	# Interior fire in the backdrop too, so it's already there as the pan lands (no pop-in).
	_spawn_apartment_fire()
	_add_gun_cabinet_art()


## Which of this flat's Servants the building has changed (EnemyVariants), and where each stands: {slot: {"scene", "x"}}. A pure function of the flat and the run, so the flat seen from the balcony above holds the same
## ones; never the one out on the balcony. An overgrown one roots by something growing out of the floor within its reach, or there is none; a rotten one stands where its Servant would have.
func _dress_flat(positions: Array, on_balcony: int) -> Dictionary:
	var out := {}
	var rooted: Array = []
	# (never so near the front door that stepping in wakes it: creeping past it is the way round, and nobody has had the chance yet)
	var in_x: float = ARRIVAL_X_LEFT if WorldState.get_entrance_side(apartment_id) == "left" else _arrival_x_right()
	var at: Array = ROOM_GROWTH.floor_plants(self).filter(func(px): return absf(px - in_x) > ROOTED_DOOR_CLEAR)
	for i in range(positions.size()):
		var p: Vector2 = positions[i]
		if i == on_balcony:
			continue
		var key := str(_apt_floor()) + ":" + str(snappedf(p.x, 1.0)) + ":" + str(snappedf(p.y, 1.0))
		match EnemyVariants.dress(_apt_floor(), apartment_id + key, "zombie_standard", 0.0 if at.is_empty() else 1.0):
			"zombie_overgrown":
				var x: float = EnemyVariants.stand_x_flat(at, p.x, 150.0, _x_hi(), rooted)
				if at.has(x):
					rooted.append(x)
					out[i] = {"scene": OVERGROWN_SCENE, "x": x}
			"zombie_rotten":
				out[i] = {"scene": ROTTEN_SCENE, "x": p.x}
	return out


func _spawn_passive_enemies(floor_num: int, breached: bool) -> void:
	# Same deterministic spawns as the live room, but FROZEN: no player exists in
	# a backdrop, so live AI would chase the real player up in the scene above and
	# drift out of place before the swap. Static poses match the arrival exactly.
	var positions := []
	if breached:
		var enemy_list = WorldState.get_breached_room_enemies(apartment_id, 150.0, _x_hi(), 321.0)
		for entry in enemy_list:
			positions.append(entry["position"])
	else:
		var zombie_count = WorldState.get_apartment_zombie_count(apartment_id)
		if zombie_count <= 0:
			return
		var apt_rng = RandomNumberGenerator.new()
		apt_rng.seed = hash(str(WorldState.master_seed) + "aptpos" + apartment_id)
		positions = WorldState.get_zombie_positions(zombie_count, apt_rng, 150.0, _x_hi(), 321.0)
	var std_scene = preload("res://scenes/enemy_zombie_standard.tscn")
	var dressed := {} if breached else _dress_flat(positions, WorldState.balcony_spawn_pick(apartment_id, positions.size()))
	for i in range(positions.size()):
		var pos = positions[i]
		var key = str(floor_num) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
		if WorldState.killed_zombies.has(key):
			continue
		var kind := WorldState.breach_slot_type(apartment_id, i) if breached else "standard"
		var is_big: bool = kind != "standard"        # every non-standard rig settles on the 308 line
		if dressed.has(i):
			pos.x = dressed[i]["x"]
		var z = BREACH_SCENES[kind].instantiate() if breached else (dressed[i]["scene"] if dressed.has(i) else std_scene).instantiate()
		# Frozen scenery never physics-settles: put it straight on the line the live one settles
		# onto (spawned at 321 it hung 17px low, then jumped up on landing). Key keeps the 321.
		z.position = Vector2(pos.x, ROOM_BIG_ORIGIN_Y if is_big else ROOM_STD_ORIGIN_Y)
		z.spawn_key = key
		# Scenery, not a resident: record_zombie skips pan_scenery, so freeing the backdrop (step
		# back inside, or the commit) never writes its +1-floor world position into the live
		# apartment's memory (it came back 160px under the floor).
		z.add_to_group("pan_scenery")
		add_child(z)
		# Memory is stored in the apartment's OWN coordinates; this room sits a floor down in the
		# pan, so apply it LOCALLY (apply_saved_zombie sets global_position — it put a remembered
		# zombie up in the apartment ABOVE, 160px too high).
		if WorldState.apply_saved_zombie(z):
			var mem: Dictionary = WorldState.zombie_positions[key]
			z.position = Vector2(float(mem.get("x", pos.x)), float(mem.get("y", pos.y)))
		elif not breached and i == WorldState.balcony_spawn_pick(apartment_id, positions.size()):
			_seed_on_balcony(z)          # the same seeded one the live room puts out there
		elif breached and WorldState.breach_on_wall(apartment_id, i) and z.has_method("start_on_wall"):
			# the same nest crawler up the same wall the live room will have
			z.start_on_wall("ceiling" if posmod(hash(key + "ceiling"), 3) == 0 else "wall",
				z.global_position.y, str(WorldState.master_seed) + key)     # placed on its 308 line above
		z.process_mode = Node.PROCESS_MODE_DISABLED   # frozen scenery


# A RISER (round 22): the zombie lying where the flat's story left its body — dormant until the player
# comes close, then it gets up (enemy_zombie_standard.start_riser). Killed = stays dead (a corpse like any
# other); woken = remembered standing like any other (apply_saved_zombie); a dormant one is never recorded,
# so it's lying there again on return. The backdrop (a balcony descent) shows it lying there, frozen.
# A REVENANT (WorldState "REVENANTS"): the resident the player killed here in an earlier run, back as a
# crawler or spitter — faster and tougher. Where they fell; remembered / killed like any enemy (its kill
# sticks across runs). The first sight of it each run, the player knows who it was.
var revenant: Node = null

var hider: Node = null          # the survivor hiding here, if any (SurvivorPlan.hider_for)
var quest_people: Array = []    # a quest flat's survivors (Quests.populate_flat)


## A HIDER (scripts/survivor.gd): crouched at the back of the flat, as far from the front door as it goes. Never in
## the tutorial's flats, a nest, a ruin or a resident's flat (SurvivorPlan.hider_flat_ok decides).
func _spawn_hider(entrance_side: String) -> void:
	var rec := SurvivorPlan.hider_for(apartment_id)
	if rec.is_empty():
		return
	var x: float = float(rec.get("x", -1.0))
	if x < 0.0:
		var far_mod := (_span - 1) if entrance_side == "left" else 0
		var k: float = float(MODULE_WIDTH) / 320.0          # the hider's spot was laid out across 70..250 of a 320 px room: the same share of today's room
		x = float(LEFT_WALL_X) + far_mod * MODULE_WIDTH + 70.0 * k + float(rec.get("spot", 0.5)) * 180.0 * k
		rec["post"] = x
	hider = Survivor.spawn(self, rec, ROOM_FEET_Y, x)
	if SurvivorPlan.rescue_status(rec) == "open" and not bool(rec.get("dead", false)):
		# A RESCUE (scripts/survivor_plan.gd): the three dead come from the front door's side, walking at them.
		SurvivorPlan.spawn_rescue_dead(self, rec, x, ROOM_STD_ORIGIN_Y, 170.0, _right_x() - 63.0, -1.0 if entrance_side == "left" else 1.0, _apt_floor(), false)


## Is a rescue ON in this flat this run (someone shouting for help, not yet saved or lost)?
func _rescue_flat_open() -> bool:
	var rec := SurvivorPlan.hider_for(apartment_id)
	return not rec.is_empty() and SurvivorPlan.rescue_status(rec) == "open" and not bool(rec.get("dead", false))


func _spawn_revenant() -> Node:
	var r := WorldState.revenant_for(apartment_id)
	if r.is_empty():
		return null
	var key := WorldState.revenant_key(apartment_id)
	if WorldState.killed_zombies.has(key):
		return null
	var scene: PackedScene = BREACH_SCENES.get(str(r.get("type", "crawler")), BREACH_SCENES["crawler"])
	var z = scene.instantiate()
	z.global_position = Vector2(clampf(float(r.get("x", 600.0)), 150.0, _x_hi()), 321.0)
	z.spawn_key = key
	z.hp_floor = _apt_floor()
	add_child(z)
	z.make_revenant()
	WorldState.apply_saved_zombie(z)
	revenant = z
	if int(r.get("seen_run", 0)) != WorldState.current_run:
		r["seen_run"] = WorldState.current_run
		var pool = WorldState.resident_lines().get("revenant", {}).get("recognise", [])
		if pool is Array and not pool.is_empty():
			HUD.show_dialogue(str(pool[randi() % pool.size()]), "", false, 4.0)
	return z


func _spawn_riser(frozen: bool) -> Node:
	if _riser_spot.is_empty():
		return null
	var key := WorldState.riser_key(apartment_id)
	if WorldState.killed_zombies.has(key):
		return null
	var z = preload("res://scenes/enemy_zombie_standard.tscn").instantiate()
	var feet: Vector2 = _riser_spot["pos"]
	var dir: float = _riser_spot["dir"]
	# its standing origin on the walking line (304 → feet 353); lying, its heels are at `feet`
	z.position = Vector2(feet.x + dir * z.RISER_HEELS, ROOM_STD_ORIGIN_Y)
	z.spawn_key = key
	if frozen:
		z.add_to_group("pan_scenery")
	add_child(z)
	# the art may have laid it a little behind / in front of the walking line: it lies there, and gets up
	# onto the line as it rises
	var lie_dy: float = feet.y - (ROOM_STD_ORIGIN_Y + z.RISER_FEET)
	if frozen:
		z.start_riser(dir, str(WorldState.master_seed) + key, lie_dy)
		z.process_mode = Node.PROCESS_MODE_DISABLED
	elif not WorldState.apply_saved_zombie(z):
		z.start_riser(dir, str(WorldState.master_seed) + key, lie_dy)
	return z


func _spawn_world_drops(floor_num: int, apt_override: String = "") -> void:
	var scene_path = _own_scene_path()
	var apt := apt_override if apt_override != "" else WorldState.current_apartment_id
	var drops = WorldState.get_world_drops_for_floor(floor_num, scene_path, apt)
	if drops.is_empty():
		return
	var drop_scene = preload("res://scenes/world_drop.tscn")
	for drop_key in drops:
		var data = drops[drop_key]
		var drop = drop_scene.instantiate()
		drop.item_id = data["item_id"]
		drop.amount = int(data.get("amount", 0))
		drop.instance_data = data.get("instance", {})
		drop.drop_key = drop_key
		drop.target_apartment = data.get("target_apartment", "")
		drop.global_position = Vector2(data["x"], data["y"])
		add_child(drop)

## Quest 006's neighbour, if nobody came in time: they lie where they stood, and the flat is an ordinary breach round them.
func _lay_breach_body() -> void:
	var qid := QuestBreach.quest_of(apartment_id)
	if qid != "" and QuestBreach.status(qid) == "lost":
		quest_people = [Survivor.spawn(self, QuestBreach.record(qid), ROOM_FEET_Y, -1.0, passive)]


func _spawn_breached_enemies() -> void:
	# A breach room: its LEADER in slot 0 (WorldState.breach_leader — a big zombie, a crawler nest, a
	# long-arm or a spitter) carries the room's key; the pack follows the leader. Slot 0 is bound to
	# the leader for good: a dead leader stays dead and the survivors stay what they are.
	var floor_num = WorldState.current_floor
	var enemy_list = WorldState.get_breached_room_enemies(apartment_id, 150.0, _x_hi(), 321.0)
	var key_target := WorldState.breach_key_target(apartment_id)
	for i in range(enemy_list.size()):
		var entry = enemy_list[i]
		var key = str(floor_num) + ":" + str(snappedf(entry["position"].x, 1.0)) + ":" + str(snappedf(entry["position"].y, 1.0))
		if WorldState.killed_zombies.has(key):
			continue
		var kind := WorldState.breach_slot_type(apartment_id, i)
		var z = BREACH_SCENES[kind].instantiate()
		var bpos: Vector2 = entry["position"]
		if not _arrived_by_balcony:
			bpos.x = _arrival_clear_x(z, bpos.x, WorldState.get_entrance_side(apartment_id) == "left")
		z.global_position = bpos
		z.spawn_key = key
		if i == 0 and kind == "big":
			z.drops_key = true
			z.key_target_apartment = key_target
		add_child(z)
		if i == 0 and kind != "big":
			z.make_breach_leader(key_target)
		z.make_breach_body()
		var remembered: bool = WorldState.apply_saved_zombie(z)
		if not remembered and WorldState.breach_on_wall(apartment_id, i) and z.has_method("start_on_wall"):
			var on_ceiling := posmod(hash(key + "ceiling"), 3) == 0
			# its floor line: the settled 308 in this room's own space (the room may sit offset in a pan)
			var room_y: float = (get("global_position") as Vector2).y
			z.start_on_wall("ceiling" if on_ceiling else "wall", room_y + ROOM_BIG_ORIGIN_Y,
				str(WorldState.master_seed) + key)
	_plan_breach_entrants()
	_onslaught = breach_threat_alive()


# --- THE ONSLAUGHT (round 88; owner: "I need that room to be an onslaught, they need to just come and not stop, when I am in the first module, they need to just come. It's a boss room, so it needs difficulty"). From the
# moment the player is in, everything alive in a breach flat knows where they are and keeps knowing: the pack hurries across the room (`rush`), the ones on the walls let go one after another, one out on the balcony comes
# in, and more walk in through the torn-out door (`_entrants_tick`). Hiding and a thrown can still work on them: neither is talked over. Quest 006's flat is not one of these (its pack is busy with somebody else).
const ONSLAUGHT_AFTER := 0.6          # the time it takes a head to turn
const ONSLAUGHT_EVERY := 0.5
const ONSLAUGHT_ALERT := 12.0
var _onslaught := false
var _onslaught_clock := 0.0
var _onslaught_next := ONSLAUGHT_AFTER


func _onslaught_tick(delta: float) -> void:
	if not _onslaught or passive:
		return
	_onslaught_clock += delta
	if _onslaught_clock < _onslaught_next:
		return
	_onslaught_next = _onslaught_clock + ONSLAUGHT_EVERY
	var pl = get_node_or_null("Player")
	if not is_instance_valid(pl) or pl.get("is_dead") == true:
		return
	var up := 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if not is_ancestor_of(z) or z.get("is_dead") == true or not z.has_method("alert_to_noise") or z.get("is_distracted") == true or Stealth.sight_blocked(z, pl):
			continue
		z.set("rush", WorldState.BREACH_RUSH)
		if z.has_method("is_on_wall_mode") and z.is_on_wall_mode():
			z.drop_from_wall(0.3 + 0.9 * up)
			up += 1
			continue
		if float(z.alert_timer) < ONSLAUGHT_ALERT * 0.5 or z.get("_alert_positional") == true:
			z.alert_to_noise(ONSLAUGHT_ALERT)



# --- BREACH MUSIC (owner round 46: "a more pulse pounding track… that fits horror themes for entering breach rooms"; round 48l: "keep it on longer… turn that song into a
# sort of victory song when the room is clear") ---------------------------------------------------------------------------------------------------------
# The moment a breach flat is entered with its pack still standing, the pulse (assets/audio/music/breach_loop.ogg) takes over from the exploration bed
# (`Game.music_claim`). When the last of the dead in this flat is down and nobody else is still due through the front door the SAME SONG turns to its won
# self (breach_clear_loop.ogg — `Game` hands it over on the beat and fires the win hit) and stays on for `BREACH_WON_HOLD` seconds — three runs of the loop —
# before it drains back to the bed. Someone arriving again (a late entrant, a riser) flips it straight back to the fight. Leaving the flat ends it at once
# (`_exit_tree` releases; `Game` also drops a claim whose node left the tree). Live rooms only.
const BREACH_MUSIC_POLL := 0.5
const BREACH_WON_HOLD := 82.0                  # three turns of the 16-bar loop (27.43 s each)
var _breach_music_phase := ""                  # "" (none) | "fight" | "won"
var _breach_music_clock := 0.0
var _breach_won_clock := 0.0


## True while anything hostile and alive stands in THIS flat (the pack, its leader, a wall crawler, an entrant already in) or an entrant is still due.
func breach_threat_alive() -> bool:
	if not _entrant_todo.is_empty():
		return true
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and is_ancestor_of(z) and z.get("is_dead") != true:
			return true
	return false


func _begin_breach_music() -> void:
	if passive or not breach_threat_alive():
		return
	_breach_music_phase = "fight"
	_breach_music_clock = 0.0
	Game.music_claim(self, "breach")


## Called every frame with the frame's delta: polls the threat twice a second and runs the hold on the won song.
func _breach_music_tick(delta: float) -> void:
	if _breach_music_phase == "":
		return
	if _breach_music_phase == "won":
		_breach_won_clock += delta
	_breach_music_clock += delta
	if _breach_music_clock < BREACH_MUSIC_POLL and _breach_won_clock < BREACH_WON_HOLD:
		return
	_breach_music_clock = 0.0
	var alive := breach_threat_alive()
	if _breach_music_phase == "fight" and not alive:
		_breach_music_phase = "won"
		_breach_won_clock = 0.0
		Game.music_claim(self, "breach_clear")
	elif _breach_music_phase == "won":
		if alive:
			_breach_music_phase = "fight"
			Game.music_claim(self, "breach")
		elif _breach_won_clock >= BREACH_WON_HOLD:
			_breach_music_phase = ""
			Game.music_release(self)


const ENTRANT_FAR := 150.0           # (something coming through a door left ajar waits until the player is this far from it: `_ajar_tick`)
# --- BREACH ENTRANTS: more come in through the torn-out front door, one after another (WorldState.breach_entrants) ---------------------------
# Not part of the pack in the flat: they arrive from the corridor, fading in out of the dark doorway with a crash of splintered wood, and locked on to the player, so a breach flat closes from BOTH ends. They
# do not wait for anybody to walk in further (round 88: until then they held off while the player stood near the door, which is where a player with a good bat stands): with the player AT the door the crash
# comes first and the body ENTRANT_WARN later. A killed one stays dead (kill memory under its own key); one that was still alive when the player left is remembered standing inside; leaving before it comes in
# costs nothing (it is planned again on the next visit).
const ENTRANT_NEAR := 90.0
const ENTRANT_WARN := 1.2
const ENTRANT_FADE := 0.55
const ENTRANT_ALERT := 12.0
const ENTRANT_CRASH := preload("res://assets/audio/impacts/impactWood_heavy_000.ogg")
var _entrant_todo: Array = []        # [{key, delay}] not in yet
var _entrant_clock := 0.0


func _plan_breach_entrants() -> void:
	_entrant_todo.clear()
	_entrant_clock = 0.0
	for i in range(WorldState.breach_entrants(apartment_id)):
		var key := WorldState.breach_entrant_key(apartment_id, i)
		if WorldState.killed_zombies.has(key):
			continue
		if WorldState.zombie_positions.has(key):          # came in on an earlier visit and was left alive: it is inside now
			var z = BREACH_SCENES[WorldState.breach_entrant_kind(apartment_id, i)].instantiate()
			z.spawn_key = key
			z.set_meta("_door_entrant", true)             # it may have been left standing in the doorway, in the wall: `_contain_the_dead` lets it walk in, never hauls it through the player who has just arrived beside it
			add_child(z)
			WorldState.apply_saved_zombie(z)
			continue
		_entrant_todo.append({"key": key, "kind": WorldState.breach_entrant_kind(apartment_id, i), "delay": WorldState.breach_entrant_delay(apartment_id, i)})


func _entrants_tick(delta: float) -> void:
	if _entrant_todo.is_empty():
		return
	var pl = get_node_or_null("Player")
	var door = get_node_or_null("Area2D")
	if not is_instance_valid(pl) or door == null or pl.get("is_dead") == true or pl.get("is_dying") == true or pl.get("is_cutscene") == true:
		return
	_entrant_clock += delta
	while not _entrant_todo.is_empty() and _entrant_clock >= float(_entrant_todo[0]["delay"]) and _breach_alive() < WorldState.BREACH_ALIVE_MAX:
		if absf(pl.global_position.x - door.global_position.x) < ENTRANT_NEAR and not _entrant_todo[0].has("warned"):
			_entrant_todo[0]["warned"] = true
			_entrant_todo[0]["delay"] = _entrant_clock + ENTRANT_WARN
			_entrant_crash(door)
			return
		var e: Dictionary = _entrant_todo.pop_front()
		_enter_through_the_door(String(e["key"]), str(e.get("kind", "standard")), door)
		if not e.has("warned"):
			_entrant_crash(door)


func _breach_alive() -> int:
	var n := 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_ancestor_of(z) and z.get("is_dead") != true:
			n += 1
	return n


func _enter_through_the_door(key: String, kind: String, door: Node) -> void:
	var left := WorldState.get_entrance_side(apartment_id) == "left"
	var z = BREACH_SCENES[kind].instantiate()
	z.spawn_key = key
	z.global_position = Vector2(door.global_position.x + (14.0 if left else -14.0), WorldState.BREACH_SPAWN_Y)
	z.set_meta("_door_entrant", true)                     # starts in the doorway, in the wall: `_contain_the_dead` lets it walk in
	add_child(z)
	z.make_way()                                          # passable until it is clear of the player: it can never wall them off
	var spr = z.get_node_or_null("AnimatedSprite2D")
	if spr != null:
		spr.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(spr, "modulate:a", 1.0, ENTRANT_FADE)
	z.alert_to_noise(ENTRANT_ALERT)                       # no source: it knows where they are


func _entrant_crash(door: Node) -> void:
	var crash := AudioStreamPlayer2D.new()
	crash.stream = ENTRANT_CRASH
	crash.pitch_scale = randf_range(0.85, 0.95)
	crash.volume_db = -3.0
	crash.max_distance = 1100.0
	add_child(crash)
	crash.global_position = Vector2(door.global_position.x, WorldState.BREACH_SPAWN_Y)
	crash.finished.connect(crash.queue_free)
	crash.play()


# --- FLAT FOLLOWERS: the dead that were chasing the player come in after them (WorldState "FLAT FOLLOWERS", owner round 49m) -------------------------
# Not part of the flat's own roll: they were on the player's heels in the corridor, so they arrive a moment after the player does (`delay`: the gap they had to
# close at their own pace, 1.5-4.5 s), through the front door, fading in out of the doorway with the door's own creak, passable until clear of the player
# (`make_way`) and locked on. The corridor's slot for each is marked `followed_away` only once it is in (leave before that and it is still out there). A
# killed one stays dead (kill memory under its own key); one left alive is standing where it was when the player returns.
const FOLLOW_DOOR_SFX := preload("res://assets/audio/doors/doorOpen_2.ogg")
const FOLLOW_FADE := 0.45
const FOLLOW_ALERT := 12.0
var _follow_todo: Array = []         # [{origin, kind, hp, delay}] still outside the door
var _follow_clock := 0.0


func _plan_flat_followers(incoming: Array) -> void:
	_follow_todo.clear()
	_follow_clock = 0.0
	_ajar_todo.clear()
	_ajar_clock = 0.0
	# Ones that came in on an earlier visit and were left alive: they are inside, standing where they were.
	var prefix := WorldState.flat_follow_prefix(apartment_id)
	for k in WorldState.zombie_positions.keys():
		var key := str(k)
		var kind := key.get_slice(":", 4)                 # <floor>:flat_in:<flat>:<origin>:<kind>
		if not key.begins_with(prefix) or WorldState.killed_zombies.has(key) or not (kind in WorldState.FLAT_FOLLOW_KINDS):
			continue
		var z = BREACH_SCENES[kind].instantiate()
		z.spawn_key = key
		z.is_follower = true
		add_child(z)
		WorldState.apply_saved_zombie(z)
	for rec in incoming:
		if rec is Dictionary and str(rec.get("kind", "")) in WorldState.FLAT_FOLLOW_KINDS and str(rec.get("origin", "")) != "":
			if bool(rec.get("ajar", false)):
				_ajar_todo.append(rec)          # came through a door left open: not a chase - see _ajar_tick
			else:
				_follow_todo.append(rec)


func _followers_tick(delta: float) -> void:
	if _follow_todo.is_empty():
		return
	var pl = get_node_or_null("Player")
	var door = get_node_or_null("Area2D")
	if not is_instance_valid(pl) or door == null or pl.get("is_dead") == true or pl.get("is_dying") == true or pl.get("is_cutscene") == true:
		return
	_follow_clock += delta
	var came := 0
	while not _follow_todo.is_empty() and _follow_clock >= float(_follow_todo[0]["delay"]):
		if _follower_enters(_follow_todo.pop_front(), door):
			came += 1
	if came > 0:
		HUD.show_feedback("Something followed you in.")


# --- A DOOR LEFT AJAR (WorldState "DOORS LEFT AJAR", owner 2026-12-07): on the visits the player does not close the door behind them, something on the floor may wander in after them. Not a chase: it
# comes AJAR_FIRST_DELAY.. seconds after the player is well clear of the door (like a breach's entrants, `_entrants_tick`), with the door's creak and no words, unaware, to look just inside.
var _ajar_todo: Array = []           # [{origin, kind, hp, delay, ajar}] still out in the corridor
var _ajar_clock := 0.0


func _ajar_tick(delta: float) -> void:
	if _ajar_todo.is_empty():
		return
	var pl = get_node_or_null("Player")
	var door = get_node_or_null("Area2D")
	if not is_instance_valid(pl) or door == null or pl.get("is_dead") == true or pl.get("is_dying") == true or pl.get("is_cutscene") == true:
		return
	if absf(pl.global_position.x - door.global_position.x) < ENTRANT_FAR:
		return                                            # the clock only runs once they are well clear of the door
	_ajar_clock += delta
	while not _ajar_todo.is_empty() and _ajar_clock >= float(_ajar_todo[0]["delay"]):
		_follower_enters(_ajar_todo.pop_front(), door)


# The door shutting behind the player: its latch, heard from the doorway a moment after they come in (owner 2026-12-07: "we always see the door close"). On the visits they leave it open there is no latch -
# the missing sound is the tell. Only for an ordinary flat entered by its front door under the real game's rules.
const LATCH_CUE := preload("res://assets/audio/doors/metalLatch.ogg")
const LATCH_CUE_DELAY := 0.9


func _latch_cue_due() -> bool:
	return _arrived_by_door and WorldState.follow_rule and WorldState.flat_follow_allowed(apartment_id) and not WorldState.door_is_ajar(apartment_id)


func _door_latch_cue() -> void:
	var door = get_node_or_null("Area2D")
	if door == null or not _latch_cue_due():
		return
	var latch := AudioStreamPlayer2D.new()
	latch.stream = LATCH_CUE
	latch.pitch_scale = randf_range(0.9, 1.1)
	latch.volume_db = -14.0
	latch.max_distance = 1100.0
	add_child(latch)
	latch.global_position = door.global_position
	latch.finished.connect(latch.queue_free)
	latch.play()


## One chaser walks in through the front door. false when it could not (already inside, or already dead here).
func _follower_enters(rec: Dictionary, door: Node) -> bool:
	var kind := str(rec["kind"])
	var origin := str(rec["origin"])
	var key := WorldState.flat_follow_key(apartment_id, origin, kind)
	if WorldState.killed_zombies.has(key) or WorldState.zombie_positions.has(key):
		return false
	var left := WorldState.get_entrance_side(apartment_id) == "left"
	var z = BREACH_SCENES[kind].instantiate()
	z.spawn_key = key
	z.is_follower = true
	z.follow_origin = origin
	z.global_position = Vector2(door.global_position.x + (14.0 if left else -14.0), WorldState.BREACH_SPAWN_Y)
	z.set_meta("_door_entrant", true)                                            # starts in the doorway, in the wall: `_contain_the_dead` lets it walk in
	add_child(z)
	z.current_hp = clampi(int(rec.get("hp", z.max_hp)), 1, int(z.max_hp))       # as hurt as it was out in the corridor
	z.make_way()                                                                 # passable until it is clear of the player: it can never wall them off
	var spr = z.get_node_or_null("AnimatedSprite2D")
	if spr != null:
		spr.modulate.a = 0.0
		create_tween().tween_property(spr, "modulate:a", 1.0, FOLLOW_FADE)
	if bool(rec.get("ajar", false)):
		# it wandered in through a door left open and has NOT noticed anyone: it comes to look just inside (EnemyMind: investigate, then search), and what it notices from there decides the rest
		var peek_x: float = door.global_position.x + (WorldState.AJAR_PEEK if left else -WorldState.AJAR_PEEK)
		z.alert_to_noise(FOLLOW_ALERT, Vector2(peek_x, z.global_position.y))
	else:
		z.alert_to_noise(FOLLOW_ALERT)                                           # no source: it knows where they are
	WorldState.followed_away[origin] = true                                      # its corridor slot is empty now - no copy out there
	WorldState.zombie_positions.erase(origin)
	var creak := AudioStreamPlayer2D.new()
	creak.stream = FOLLOW_DOOR_SFX
	creak.pitch_scale = randf_range(0.85, 0.95)
	creak.volume_db = -2.0
	creak.max_distance = 1100.0
	add_child(creak)
	creak.global_position = z.global_position
	creak.finished.connect(creak.queue_free)
	creak.play()
	return true


func _spawn_corpses(floor_num: int, apt_id: String = "") -> void:
	var scene_path = _own_scene_path()
	var corpse_positions = WorldState.get_corpse_positions_for_floor(floor_num, scene_path, apt_id)
	if corpse_positions.is_empty():
		return
	# One way to lay a body, shared with the corridors, the hallway and the lobby: it is the size of the thing that died (read off its own scene) and lies where it lay — its drawn feet on the
	# player's row, as a living enemy's sprite is lifted (EnemyFeet), then CorpseDepth draws it in front of a player level with it (corpse_sprite.gd; a hard-coded x3 here once made every re-entered body three times as big).
	for entry in corpse_positions:
		CorpseSprite.lay(self, str(entry["type"]), entry["pos"])


# An anchor that's already been searched but still holds an item is known loot —
# the player should be able to re-access it by standing near it, without having to
# turn to face it. Unsearched anchors still require facing (discovery).
func _is_anchor_selectable(anchor: Node) -> bool:
	if not anchor.is_in_range:
		return false
	# Stepped up at set-back furniture you can't turn (no walking up there), so every node of the
	# spot is on offer, either side of you — Tab / wheel / click between them.
	if anchor.get("back_spot") != null:
		return true
	if WorldState.is_anchor_searched(anchor.apartment_id, anchor.name):
		var has_item = WorldState.get_anchor_item(anchor.apartment_id, anchor.name) != "" or \
					   WorldState.is_anchor_a_key(anchor.apartment_id, anchor.name)
		if has_item:
			return true
	return _is_player_facing_anchor(anchor)


func _is_player_facing_anchor(anchor: Node) -> bool:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	var sprite = player.get_node_or_null("AnimatedSprite2D")
	if sprite == null:
		return false
	var diff = anchor.global_position.x - player.global_position.x
	if abs(diff) < 8.0:
		return true
	if not sprite.flip_h and diff > 0:
		return true
	if sprite.flip_h and diff < 0:
		return true
	return false


# THE DEAD STAY INSIDE THE WALLS (owner 2026-12-02: "there are enemies trapped behind the walls"). An enemy's collision shape is about 20 px wide but its DRAWING is 80-200 px wide, so one standing against an end wall
# had up to 60 px of its body drawn inside the wall (found by tools/enemy_wall_probe.tscn: 0 bodies in solids, but dozens of sprites 24-62 px past a wall). Each physics tick every living enemy in the flat is kept
# where its VISIBLE pixels (measured once per kind from its Idle / Walk / Attack frames, not the empty cell) stay between the two walls' feet.
# (Owner 2026-12-07, an enemy drawn past a flat's end wall, "still not fixed": the clamp only began once an enemy had STOOD inside [lo, hi] once - meant for the ones that walk in through the front door - so an enemy the room
# itself had placed with its drawn body already past a wall was never touched. The measured case: a Chimera leader at the far end of a breached flat, its lashes 55-103 px into the wall. Now only a door entrant
# (`_door_entrant`) is let walk in from the wall; every other enemy is held inside from the first tick the walls are known.)
# (Round 53e, the descent bot sat 30 s pinned at a flat's end while a chasing Servant stood 46 px off: the drawn body's reach (60 px for the standard one) holds its ORIGIN that far from the wall foot,
# and the player may stand 13 px from the foot, so for the last ~10 px at either end nothing that bites could ever get within its reach - a place to be safe from everything, found by walking
# into the corner. The limit now gives way as far as a player standing at the end needs: an enemy may stand where it can strike them (its `attack_reach()`), no nearer the wall than that.)
var _dead_extents: Dictionary = {}


func _physics_process(_delta: float) -> void:
	process_physics_priority = 100        # AFTER the enemies' own physics each tick (the default 0 runs before them, so a body that stepped into the wall undid the clamp)
	_contain_the_dead()


## (left, right) of a kind's visible pixels from the CENTRE of its cell, in texture px (cached per scene).
func _visible_extents(z: Node) -> Vector2:
	var key: String = z.scene_file_path
	if _dead_extents.has(key):
		return _dead_extents[key]
	var spr = z.get_node_or_null("AnimatedSprite2D")
	var l := 0.0
	var r := 0.0
	if spr != null and spr.sprite_frames != null:
		for anim in ["Idle", "Walk", "Attack"]:                 # (the attack art is the widest: a raised arm, a lure, a lunge)
			if not spr.sprite_frames.has_animation(anim):
				continue
			for i in range(spr.sprite_frames.get_frame_count(anim)):
				var tex = spr.sprite_frames.get_frame_texture(anim, i)
				var img: Image = tex.get_image() if tex != null else null
				if img == null or img.is_empty():
					continue
				var used: Rect2i = img.get_used_rect()
				if used.size.x <= 0:
					continue
				var half: float = float(img.get_width()) * 0.5
				l = maxf(l, half - float(used.position.x))
				r = maxf(r, float(used.end.x) - half)
	var out := Vector2(l, r)
	_dead_extents[key] = out
	return out


const END_REACH_SLACK := 2.0           # px inside its attack reach an enemy may stand from a player cornered at a flat's end (it must be able to hit, not just touch)


func _contain_the_dead() -> void:
	if wall_foot_right <= wall_foot_left + 100.0:
		return
	var pl = get_node_or_null("Player")
	for z in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(z) or not (z is CharacterBody2D) or not is_ancestor_of(z):
			continue
		if z.get("is_dead") == true or z.collision_layer & 1 == 0 or str(z.get("wall_mode")) in ["wall", "ceiling"]:
			continue
		var spr = z.get_node_or_null("AnimatedSprite2D")
		if spr == null:
			continue
		var ext: Vector2 = _visible_extents(z)
		if ext.x + ext.y <= 0.0:
			continue
		var s: float = absf(spr.global_scale.x)
		var centre_off: float = spr.global_position.x - z.global_position.x
		var left_reach: float = (ext.y if spr.flip_h else ext.x) * s - centre_off          # how far the visible body reaches left / right of the origin (a flip mirrors it)
		var right_reach: float = (ext.x if spr.flip_h else ext.y) * s + centre_off
		var lo: float = wall_foot_left + maxf(left_reach, 0.0)
		var hi: float = wall_foot_right - maxf(right_reach, 0.0)
		if hi <= lo + 20.0:
			continue
		if pl != null and z.has_method("attack_reach"):          # a player standing at an end must stay within reach of what is after them (see above)
			var reach: float = maxf(float(z.call("attack_reach")) - END_REACH_SLACK, 0.0)
			hi = maxf(hi, pl.global_position.x - reach)
			lo = minf(lo, pl.global_position.x + reach)
		var x: float = z.global_position.x
		if z.has_meta("_door_entrant") and not z.has_meta("_in_flat"):    # one coming in through the front door (a follower, a breach entrant) starts IN the doorway, in the wall: it is let walk in; it is contained from the first moment it stands inside
			if x >= lo and x <= hi:
				z.set_meta("_in_flat", true)
			continue
		if x < lo:
			z.global_position.x = lo
			if z.velocity.x < 0.0:
				z.velocity.x = 0.0
		elif x > hi:
			z.global_position.x = hi
			if z.velocity.x > 0.0:
				z.velocity.x = 0.0


func _process(_delta: float) -> void:
	_breach_music_tick(_delta)
	_onslaught_tick(_delta)
	_entrants_tick(_delta)
	_followers_tick(_delta)
	_ajar_tick(_delta)
	_tutorial_process(_delta)
	_apartment_fire_process(_delta)
	_maintenance_process(_delta)

	if not WorldState.is_scavenge_mode:
		for i in interactables:
			if is_instance_valid(i):
				i.is_selected = false
		return

	var nearby: Array = []
	for i in interactables:
		if not is_instance_valid(i):
			continue
		if _is_anchor_selectable(i):
			nearby.append(i)

	for i in interactables:
		if is_instance_valid(i):
			i.is_selected = false

	if nearby.is_empty():
		selected_index = 0
		return

	selected_index = clamp(selected_index, 0, nearby.size() - 1)

	# WHICH node [interact] answers follows the player: the nearest in reach, a put-away one standing aside (scripts/node_pick.gd); Tab / the wheel / a click is a choice that stands until they walk on
	# (owner round 54b: after a find, walking to the next drawer left the first one selected - E took the old item again and the closed one was only reachable with Tab).
	var picker := get_tree().get_first_node_in_group("player") as Node2D
	var picker_pos: Vector2 = picker.global_position if picker != null else Vector2.ZERO
	var tab: int = 1 if Input.is_action_just_pressed("ui_focus_next") else (-1 if Input.is_action_just_pressed("ui_focus_prev") else 0)
	_select_nearest(nearby, picker_pos, get_tree().get_first_node_in_group("loot_ui"), tab)

	nearby[selected_index].is_selected = true


## Set `selected_index` (into the non-empty `nearby`) for this frame: Tab / back-Tab (`tab` = +1 / -1) step to the next / previous node and PIN that choice; otherwise the choice follows the player
## (scripts/node_pick.gd). Split out of `_process` so tests/node_pick_test.gd can drive the real thing over stub nodes.
func _select_nearest(nearby: Array, picker_pos: Vector2, loot_ui: Node, tab: int = 0) -> void:
	if nearby.is_empty():
		selected_index = 0
		return
	selected_index = clampi(selected_index, 0, nearby.size() - 1)
	if tab != 0:
		selected_index = posmod(selected_index + tab, nearby.size())
		_node_pick.pin(nearby[selected_index], picker_pos.x)
	else:
		selected_index = clampi(_node_pick.follow(nearby, picker_pos, loot_ui, selected_index), 0, nearby.size() - 1)


func _input(event: InputEvent) -> void:
	if WorldState.loot_open:
		return  # the loot panel owns input while it's open (take with E / click)
	if not WorldState.is_scavenge_mode:
		return

	var nearby: Array = []
	for i in interactables:
		if not is_instance_valid(i):
			continue
		if _is_anchor_selectable(i):
			nearby.append(i)

	# Left-click scavenge must work even when no anchor is in range yet — that's
	# exactly when you click a FAR anchor to walk over to it. So handle LMB
	# before the nearby-empty guard; unhandled clicks fall through to the
	# player's own click-to-move in _unhandled_input.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if HUD.pointer_over_widget(event.position):
			return                      # a tap on an on-screen button / HUD widget is not a click on the room
		var mouse_world = _get_mouse_world_pos()
		var player = get_tree().get_first_node_in_group("player")
		var clicked_index = _get_clicked_interactable(nearby, mouse_world) if not nearby.is_empty() else -1
		if clicked_index >= 0 and InteractArbiter.click_waits(self):
			if player != null and InteractArbiter.player_hidden(self):
				player.set_move_target(nearby[clicked_index].global_position.x, nearby[clicked_index])      # out of the hiding place first, then the search: never from in there
				get_viewport().set_input_as_handled()
			return
		if clicked_index >= 0:
			selected_index = clicked_index
			if player != null:
				_node_pick.pin(nearby[selected_index], player.global_position.x)
			WorldState.interaction_handled = false
			nearby[selected_index].try_interact()
			get_viewport().set_input_as_handled()
			return
		# Distant anchor under the cursor: walk over and loot on arrival.
		for anchor in interactables:
			if not is_instance_valid(anchor) or not anchor.visible:
				continue
			if anchor.global_position.distance_to(mouse_world) <= 30.0:
				if player != null and player.has_method("set_move_target"):
					player.set_move_target(anchor.global_position.x, anchor)
					get_viewport().set_input_as_handled()
				return
		# Empty ground: let the player's _unhandled_input walk there.
		return

	if nearby.is_empty():
		return

	# item_next / item_prev (the wheel, LB / RB) pick between scavenge nodes only while there is a choice;
	# with one in reach they stay the player's item cycle, so the event is left alone.
	if nearby.size() > 1 and not event.is_echo():
		if event.is_action_pressed("item_next") or event.is_action_pressed("item_prev"):
			var step: int = 1 if event.is_action_pressed("item_next") else -1
			selected_index = posmod(selected_index + step, nearby.size())
			var wheeler := get_tree().get_first_node_in_group("player") as Node2D
			if wheeler != null:
				_node_pick.pin(nearby[selected_index], wheeler.global_position.x)
			get_viewport().set_input_as_handled()
			return

	# The interact key (whatever it is bound to — it used to be a hard-coded E).
	# Search first: Space (round 84); [interact] when nothing of its own is in reach.
	var press: String = "search" if event.is_action_pressed("search") else ("interact" if event.is_action_pressed("interact") else "")
	if press != "" and not event.is_echo():
		WorldState.interaction_handled = false
		var chosen = nearby[clamp(selected_index, 0, nearby.size() - 1)]
		if InteractArbiter.take(chosen, true, press):         # a body / drop / door / [Talk] nearer than this node answers the press instead
			chosen.try_interact()
			get_viewport().set_input_as_handled()
		return


func _get_mouse_world_pos() -> Vector2:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return Vector2.ZERO
	var cam = player.get_node_or_null("Camera2D")
	if cam == null:
		return Vector2.ZERO
	return cam.get_screen_center_position() + (get_viewport().get_mouse_position() - get_viewport().get_visible_rect().size / 2) / cam.zoom


func _get_clicked_interactable(nearby: Array, mouse_world: Vector2) -> int:
	var best_index = -1
	var best_dist = CLICK_RADIUS
	for i in range(nearby.size()):
		var d = nearby[i].global_position.distance_to(mouse_world)
		if d <= best_dist:
			best_dist = d
			best_index = i
	return best_index
