extends Node2D

# Player stair-arrival spawns. Y is the CORRIDOR PLANE ORIGIN: 386 puts the player's
# collision-bottom (origin + 33, capsule pos 2 + half-height 31) on the shared floor
# line 419 — the EXACT plane every enemy's feet rest on (measured). The old 391 sat the
# player 5px BELOW that line (feet 424), so it stood a touch under the enemies and its
# legs poked beneath corpses. Never spawn the player off this plane. (See docs/Y_PLANES.md.)
const PLAYER_PLANE_Y := 386.0
const SPAWN_LEFT_TOP = Vector2(148, PLAYER_PLANE_Y)
const SPAWN_LEFT_BOTTOM = Vector2(188, PLAYER_PLANE_Y)
const SPAWN_RIGHT_TOP = Vector2(1201, PLAYER_PLANE_Y)
const SPAWN_RIGHT_BOTTOM = Vector2(1162, PLAYER_PLANE_Y)

# Stair-pan support: a building_floors can be built as a PASSIVE backdrop for a
# specific floor — no player, enemies, corpses, drops, or merchant — so the
# seamless pan (StairPan) can show the adjacent floor beside the live one. Set
# these BEFORE add_child(). setup_floor -1 = use WorldState.current_floor.
var setup_floor: int = -1
var passive: bool = false

# Where a zombie actually RESTS after move_and_slide resolves its spawn overlap
# with the floor (spawn y is 388; recovery lifts it to ~370). Scenery zombies on
# a pan backdrop have no physics step, so they must be placed here directly or
# they sit sunk in the floor and warp upward on arrival.
const ZOMBIE_SETTLED_Y := 370.0
# The Big Zombie rests HIGHER (origin 374) than the standard (370): its collision
# capsule is a different size, so its feet land on the same floor line (419) from a
# different origin — never reuse the standard's 370 for it (measured; docs/Y_PLANES.md).
const BIG_ZOMBIE_SETTLED_Y := 374.0
# Corridor enemy types (WorldState.enemy_type_for → a scene). New art-gated types
# (crawler / long-arm / spitter) slot in here; the standard is the fallback.
const ENEMY_SCENES := {
	"zombie_standard": preload("res://scenes/enemy_zombie_standard.tscn"),
	"zombie_big": preload("res://scenes/enemy_zombie_big.tscn"),
	"zombie_crawler": preload("res://scenes/enemy_zombie_crawler.tscn"),
	"zombie_flyer": preload("res://scenes/enemy_zombie_flyer.tscn"),
	"zombie_longarm": preload("res://scenes/enemy_zombie_longarm.tscn"),
	"zombie_spitter": preload("res://scenes/enemy_zombie_spitter.tscn"),
	"zombie_rotten": preload("res://scenes/enemy_zombie_rotten.tscn"),                # ...and the floors that have gone off, 20-13: the Rot Servant
	"zombie_crawler_rotten": preload("res://scenes/enemy_zombie_crawler_rotten.tscn"),     # ...and the Rot Bloated
	"zombie_overgrown": preload("res://scenes/enemy_zombie_overgrown.tscn"),    # a VARIANT of the standard (scripts/enemy_variants.gd): floors 12-6, by something growing
	"zombie_bulb": preload("res://scenes/enemy_zombie_bulb.tscn"),    # NOT a mix roll: scripts/plant_sites.gd says which floors hold one and where (`_spawn_bulb`)
}
# Settled origin Y per type (feet on the 419 floor line — MEASURED, see docs/Y_PLANES.md).
# Only the standard sits at 370; the big + all three new rigs rest at 374. Used for
# pan-backdrop scenery placement (no physics step to settle them).
## How far along the corridor from the arrival stairwell the dead roused by a BARE-HANDS crossing start (stairwell.gd / world_state.cross_blocked_stair).
const PRY_ARRIVAL_CLEAR := 330.0
const ENEMY_SETTLED_Y := {
	"zombie_standard": 370.0,
	"zombie_overgrown": 370.0,
	"zombie_rotten": 370.0,
	"zombie_crawler_rotten": 374.0,
	"zombie_big": 374.0,
	"zombie_crawler": 374.0,
	"zombie_flyer": 374.0,
	"zombie_longarm": 374.0,
	"zombie_spitter": 374.0,
	"zombie_bulb": 374.0,
}


func _exit_tree() -> void:
	# Leaving the floor: clear the screen-space smoke fog so it doesn't linger on
	# the next (fire-free) floor, and SNAPSHOT the fire's spread so it's exactly
	# where it got to when you come back. Save under the floor THIS scene built
	# (_built_floor) — NOT WorldState.current_floor, which a stair transition has
	# already advanced to the destination by the time _exit_tree fires (that bug
	# saved the fire under the wrong floor, so it was gone on return).
	if HUD.has_method("set_smoke_fog"):
		HUD.set_smoke_fog(false)
	if _fire_field != null and is_instance_valid(_fire_field):
		var floor_num: int = _built_floor if _built_floor >= 0 else (setup_floor if setup_floor >= 0 else WorldState.current_floor)
		WorldState.set_fire_cells(floor_num, _fire_field.export_state(), _fire_field.stage)
		_note_fire_scars(floor_num)
	_leave_pending_follower()


var _built_floor: int = -1             # the floor THIS scene built (for _exit_tree save)
# The cross-floor follower that has REACHED this floor but is still on its way to you (see `_spawn_follower`): {node, floor, left, up, x} - the same enemy node, parked HERE (hidden, frozen, in no group)
# until its `follow_due` runs out, when `_emerge_follower` lets it out of the stairwell you arrived by. Empty = none waiting.
var _follower_wait: Dictionary = {}
const FOLLOW_EMERGE_FADE := 0.6          # an UP flight is visible, so a follower fades out of the dark on the steps rather than appearing there (a flat's follower fades in the same way)
var _stair_backdrop_built: bool = false  # true if the passive backdrop already spawned this floor's stair enemies (go_live wakes them instead of re-spawning)


const CORRIDOR_ART_POS := Vector2(115, 243)
const CEILING_Y := 251.0                     # the underside of the corridor's drawn ceiling
const CORRIDOR_GROWTH := preload("res://scripts/corridor_growth.gd")
const CORRIDOR_DECALS := preload("res://scripts/corridor_decals.gd")   # the tilemap's used rect (1120 x 192) — the band


const LIFT_PANEL := preload("res://scripts/lift_panel.gd")
const CORRIDOR_VARIANTS := ["a", "b", "c"]
const FLOOR_SIGNS := preload("res://scripts/floor_signs.gd")


static func corridor_section(floor_num: int) -> String:
	# The building reads differently as you descend (docs/ART_REQUIREMENTS.md sectional identity):
	# the upper floors a faded hotel-like hallway, the middle tired residential, the lower
	# institutional. Same bands as the enemy tables (LOW 1-10 / MID 11-20 / HIGH 21-29).
	if floor_num >= 21:
		return "high"
	if floor_num >= 11:
		return "mid"
	return "low"


static func corridor_wear(floor_num: int) -> int:
	# ...and it gets more run-down the further down you go, inside each look too: 0 kept up
	# (29-24) .. 1 (23-18) .. 2 (17-12) .. 3 (11-6) .. 4 derelict (5-1). A pure function of the
	# floor, like everything else about its layout.
	@warning_ignore("integer_division")
	return clampi((29 - floor_num) / 6, 0, 4)


static func corridor_variant(floor_num: int, of_seed: int = WorldState.master_seed) -> String:
	# Three near-identical versions of each look (palette shift, picture order, one extra
	# fixture), seeded per floor so neighbouring floors aren't copies. Stable across runs.
	var h := hash(str(of_seed) + "corridor_variant" + str(floor_num))
	return CORRIDOR_VARIANTS[posmod(h, CORRIDOR_VARIANTS.size())]


static func corridor_base_name(floor_num: int, of_seed: int = WorldState.master_seed) -> String:
	return "corridor_%s_w%d%s" % [corridor_section(floor_num), corridor_wear(floor_num), corridor_variant(floor_num, of_seed)]


static func corridor_art_path(floor_num: int, run: int) -> String:
	# tools/art/corridor.py — per look + wear + variant, with a run-2 / run-3 (the time skip) version.
	return corridor_art_named(corridor_base_name(floor_num), run)


static func corridor_art_named(art_name: String, run: int) -> String:
	var base := "res://assets/corridor/" + art_name
	for r in range(clampi(run, 1, 3), 1, -1):
		if ResourceLoader.exists(base + "_r%d.png" % r):
			return base + "_r%d.png" % r
	return base + ".png"


static func add_corridor_art(root: Node, path: String, window_sides: Array = ["left", "right"], shade: bool = true) -> void:
	# A painted overlay over the old tile look, placed right ABOVE the TileMapLayer so every door,
	# stair sprite, the elevator, lamps, fire and actors still draw over it (same z, later in the
	# tree). Shared by the floors 1-29, the hallway (30) and the lobby (0); built in their passive
	# (stair-pan backdrop) builds too — the paths both take.
	if not ResourceLoader.exists(path) or root.get_node_or_null("CorridorArt") != null:
		return
	var art := Sprite2D.new()
	art.name = "CorridorArt"
	art.texture = load(path)
	art.centered = false
	art.position = CORRIDOR_ART_POS
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(art)
	var tm = root.get_node_or_null("TileMapLayer")
	if tm != null:
		root.move_child(art, tm.get_index() + 1)
	# DEPTH (scripts/room_depth.gd, round 49s): the dark under the ceiling and along the floor's near edge, and a long hall's own light - daylight at the stairwell windows
	# (`window_sides`: which ends have one), dimmer toward the middle where the wall lamps do their work. Part of the art, so live and backdrop agree.
	if shade:
		RoomDepth.add_to_corridor(root, window_sides, WorldState.current_run)


## The endpoint floors' version of the signs (hallway 30: left stairwell only; lobby: right only): the
## STAIRS sign over the opening, the floor number by it (the lobby has none to engrave) and the lift's
## indicator — so the top and bottom of the building say where they are like every floor between.
static func add_endpoint_signs(root: Node, floor_num: int, sides: Array, with_number: bool) -> void:
	if root.get_node_or_null("FloorSigns") != null:
		return
	var signs = FLOOR_SIGNS.new()
	signs.setup(floor_num, "high" if floor_num >= 21 else "low", sides, with_number)
	root.add_child(signs)
	var art = root.get_node_or_null("CorridorArt")
	if art != null:
		root.move_child(signs, art.get_index() + 1)
	raise_signs_over_stairs(root)


## The stair art fills its whole opening up to the lintel (round 31e), so the STAIRS sign hanging from that lintel must draw AFTER
## the stair sprites or it's hidden behind them. Moves FloorSigns just past the last stair sprite (nothing else lies in between
## that a sign overlaps).
static func raise_signs_over_stairs(root: Node) -> void:
	var signs = root.get_node_or_null("FloorSigns")
	if signs == null:
		return
	var last := -1
	for n in ["HallwayStaircaseLeft", "LobbyLeft", "HallwayStaircaseRight", "LobbyRight"]:
		var s = root.get_node_or_null(n)
		if s != null:
			last = maxi(last, s.get_index())
	if last > signs.get_index():
		root.move_child(signs, last)


func _apply_corridor_art(floor_num: int) -> void:
	add_corridor_art(self, corridor_art_path(floor_num, WorldState.current_run))
	# ...and this floor's own dressing + horror on top of it (scripts/corridor_decals.gd), so
	# floors that share a baked image still never look alike; more horror deeper / later.
	var keep: Array = [Rect2(QuestLift.PANEL_KEEP.position - CORRIDOR_ART_POS, QuestLift.PANEL_KEEP.size)] if QuestLift.floor_of() == floor_num else []
	CORRIDOR_DECALS.add_to(self, floor_num, WorldState.current_run, corridor_base_name(floor_num), CORRIDOR_ART_POS, keep)
	LIFT_PANEL.add_to(self, floor_num)          # (quest 004: the maintenance worker's wiring, by the lift)
	# ...and what has gone bad on the floors between (scripts/rot.gd: 20-13, thinning out under the green to 10): on the walls and the boards themselves, so whatever stands or was left there is in front of it, and the plants lie over it.
	CORRIDOR_GROWTH.add_to(self, floor_num, WorldState.current_run, corridor_base_name(floor_num), CORRIDOR_ART_POS, "rot")
	# ...and what is taking the building back: ivy, vines, weeds, shrubs (scripts/corridor_growth.gd —
	# depth × run via scripts/overgrowth.gd), laid over the decals and under the doors and every actor.
	CORRIDOR_GROWTH.add_to(self, floor_num, WorldState.current_run, corridor_base_name(floor_num), CORRIDOR_ART_POS)
	# ...and the EXIT sign follows the building's decay (steady / stuttering / dead — scripts/exit_sign_fx.gd).
	if get_node_or_null("ExitSignFx") == null:
		var fx = preload("res://scripts/exit_sign_fx.gd").new()
		fx.name = "ExitSignFx"
		fx.position = CORRIDOR_ART_POS
		add_child(fx)
		fx.setup(floor_num, WorldState.current_run)
		var decals = get_node_or_null("CorridorDecals")            # just above the decals (which sit right on the art)
		if decals != null:
			move_child(fx, decals.get_index() + 1)
	# ...and what says WHICH floor this is (owner round 23): stair signs, the floor number, the lift's
	# indicator (scripts/floor_signs.gd). The doors carry their own number plates (door.gd).
	if get_node_or_null("FloorSigns") == null:
		var signs = FLOOR_SIGNS.new()
		signs.setup(floor_num, corridor_section(floor_num))
		add_child(signs)
		var over = get_node_or_null("CorridorDoorDecals")         # over the decals, under every actor
		if over == null:
			over = get_node_or_null("CorridorDecals")
		if over != null:
			move_child(signs, over.get_index() + 1)
		raise_signs_over_stairs(self)


func _ready() -> void:
	add_to_group(InteractArbiter.GROUP)               # the powered lift's [E] Ride is one of the things that can answer [interact] (interact_ready)
	var floor_num = setup_floor if setup_floor >= 0 else WorldState.current_floor
	_built_floor = floor_num
	var player = get_node("Player")

	# Strip the junk row(s) above the ceiling so a floor is exactly its solid
	# content — floors then stack flush and the camera can frame one exactly.
	_strip_junk()
	_apply_corridor_art(floor_num)
	CorpseDepth.ensure(self)                          # the dead draw in front of whoever stands level with them (owner round 48h); a backdrop's node only touches bodies near the live player's row

	# A passive backdrop instance carries no live PLAYER, but it DOES show the
	# floor's enemies: during a stair pan the player must see what's waiting on
	# the next floor as it scrolls into view, instead of it materialising out of
	# thin air the instant the floor commits. They're seeded identically to the
	# live spawn, so the same zombies stay in the same places across the commit.
	if passive:
		player.queue_free()
		player = null
		_apply_doors(floor_num)
		_apply_stair_visuals(floor_num)
		# Enable the SAME two stair triggers the live spawn does, so the backdrop seeds
		# stair enemies on exactly the 2 active chokes (not all 4). _make_inert disables
		# them again below; go_live re-enables via _restore_dormant + _enable_stair_triggers.
		_enable_stair_triggers(floor_num)
		_spawn_zombies(floor_num, true)
		_spawn_survivors(floor_num, true)         # frozen scenery too (woken with the zombies in go_live)
		_spawn_corpses(floor_num)
		# Register the elevator fire-extinguisher BEFORE _spawn_world_drops so it renders
		# in the backdrop too — otherwise a floor first reached via the seamless stair PAN
		# (which builds passively then go_live's) had no extinguisher until a full _ready.
		_place_elevator_kit(floor_num)
		PlantSites.lay_parts(floor_num, scene_file_path)       # a floor held by a Bulb has the parts of a molotov on its floor (once; scripts/plant_sites.gd)
		_spawn_maintenance_door(floor_num)
		_spawn_world_drops(floor_num)
		WorldState.spawn_player_corpse_into(self, floor_num, scene_file_path, "")
		# Stair enemies in the backdrop too (frozen scenery), so they scroll into view with
		# the floor during the pan instead of popping in at the commit. go_live wakes them.
		_spawn_stair_enemies(floor_num, true)
		_stair_backdrop_built = true
		# Spawn the FIRE in the backdrop too, so a floor you're panning UP toward shows
		# its fire AS IT SCROLLS INTO VIEW, not popping in only after the commit. It's
		# visual/sim only (no collision), so _make_inert leaves it alone; go_live sees
		# it's already here and doesn't re-spawn.
		_spawn_fire(floor_num)
		_apply_fire_scars(floor_num)
		_spawn_door_fire(floor_num)
		_spawn_flood_mist(floor_num)
		# The wall sconces in the backdrop too, so they scroll into view with the floor during
		# a stair pan instead of popping in at the commit (go_live guards against a re-spawn).
		_spawn_floor_lighting(floor_num)
		_make_inert()
		return

	if WorldState.spawn_source == "stair":
		# WHERE the player emerges is derived from the floor's fixed geometry + the
		# direction travelled, NOT from the mutable stair_spawn_side (which a warp/
		# elevator could set stale). Descending, you step off the UP stair of this
		# floor (opposite the down side) at its BOTTOM; ascending, you step off the
		# DOWN stair at its TOP. This can never land you at a stairwell the visuals
		# don't show, because both read stair_down_side.
		var came_down: bool = WorldState.stair_direction != "up"
		var down_on_left: bool = WorldState.stair_down_side(floor_num) == "left"
		if came_down:
			# emerge at the UP stair (the far side from the down stair), bottom offset
			player.global_position = SPAWN_RIGHT_BOTTOM if down_on_left else SPAWN_LEFT_BOTTOM
		else:
			# emerge at the DOWN stair (same side as down_side), top offset
			player.global_position = SPAWN_LEFT_TOP if down_on_left else SPAWN_RIGHT_TOP
	elif WorldState.spawn_source == "door" and WorldState.exit_spawn_x != 0.0:
		player.global_position.x = WorldState.exit_spawn_x
		player.global_position.y = PLAYER_PLANE_Y
	elif WorldState.spawn_source == "elevator":
		# Stepped out of the lift — stand right by the elevator doors.
		player.global_position = Vector2(ELEVATOR_X, PLAYER_PLANE_Y)

	if WorldState.saved_player_x != 0.0:
		player.global_position = Vector2(WorldState.saved_player_x, WorldState.saved_player_y)
		WorldState.saved_player_x = 0.0
		WorldState.saved_player_y = 0.0

	_apply_stair_visuals(floor_num)
	_enable_stair_triggers(floor_num)

	# Assign apartment IDs and apply correct door states AFTER IDs are set
	_apply_doors(floor_num)
	if WorldState.spawn_source == "door":
		close_door_behind(self, WorldState.exit_spawn_x)   # you just came out of that flat

	_spawn_zombies(floor_num, false)
	_spawn_survivors(floor_num, false)
	_note_floor_arrival(floor_num)
	QuestBreach.call_out(self, floor_num)
	QuestBaby.call_out(self, floor_num)
	QuestWalk.arrive(self, floor_num, get_node_or_null("Player"))
	_spawn_corpses(floor_num)
	_place_elevator_kit(floor_num)
	PlantSites.lay_parts(floor_num, scene_file_path)           # a floor held by a Bulb has the parts of a molotov on its floor (once; scripts/plant_sites.gd)
	_spawn_maintenance_door(floor_num)
	_spawn_world_drops(floor_num)
	WorldState.spawn_player_corpse_into(self, floor_num, scene_file_path, "")
	_spawn_barricade_visuals(floor_num)
	_spawn_stair_enemies(floor_num)
	_spawn_follower(floor_num)
	_spawn_fire(floor_num)
	_spawn_merchant(floor_num)                    # AFTER the fire: the merchant answers to THIS floor's flames (see _spawn_merchant)
	_apply_fire_scars(floor_num)
	_spawn_door_fire(floor_num)
	_spawn_flood_mist(floor_num)
	WorldState.apply_time_tint(self, floor_num)   # ambient darkness the real lights punch through
	_spawn_floor_lighting(floor_num)              # the wall sconces (the floor's light)
	_spawn_cat(floor_num)                         # Vivianne's cat, on some floors (round 37)
	_frame_camera(player)
	# Keep the HUD floor counter honest for EVERY way of landing on a floor — not
	# just stair transitions. A dev jump / F2 rebuild used to leave it stale (e.g.
	# reading 30 while you stood on floor 24).
	HUD.update_floor_label()


# Which floor's down-stair choke each trigger represents. A choke sits on the
# staircase between two floors, keyed by the upper floor's down-stair, so a
# down-trigger checks this floor and an up-trigger checks the floor above.
const _BARRICADE_TRIGGERS := {
	"stair_left_down_trigger": 0, "stair_right_down_trigger": 0,
	"stair_left_up_trigger": 1, "stair_right_up_trigger": 1,
}
const BARRICADE_PROP := preload("res://scripts/barricade_prop.gd")
# The floor line the crate pile GROUNDS on (its bottom row sits here; the stair
# trigger sits up the opening at y 391). Tune here if the pile floats or sinks.
const BARRICADE_FLOOR_Y := 418.0


func _spawn_barricade_visuals(floor_num: int) -> void:
	# A crate prop at EACH active stairwell (both usable sides — up and down). Each
	# is told its choke floor and keeps ITSELF visible only while that stairwell is
	# barricaded (is_stair_blocked), so the crates can never disagree with the block
	# — they vanish the instant it's pried, and F2 shows/hides them live on both
	# sides. Disabled twins overlap the active one, so skip them (no double stack).
	for tname in _BARRICADE_TRIGGERS:
		var t = get_node_or_null(tname)
		if t == null or t.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var prop = BARRICADE_PROP.new()
		prop.choke_floor = floor_num + int(_BARRICADE_TRIGGERS[tname])
		prop.global_position = Vector2(t.global_position.x, BARRICADE_FLOOR_Y)
		# A DOWN stairwell has a banister beside its steps: its pile sits ON the steps (one crate wide, toward the wall) so the banister
		# stays clear and the jump over the barricade is plainly possible (round 54c; barricade_prop.gd).
		if int(_BARRICADE_TRIGGERS[tname]) == 0:
			prop.on_steps = true
			prop.global_position.x += BARRICADE_PROP.STEPS_SHIFT * (-1.0 if str(t.stair_side) == "left" else 1.0)
		add_child(prop)


# A stairwell enemy is nothing special — a STANDARD zombie that happens to be seeded ON a
# staircase instead of out on the corridor, part of the world's normal enemy population
# (NOT a hazard; hazards are barricades + fire). It waits sliced in the shaft and rises up
# to emerge onto the corridor when the player nears (enemy.enter_stairwell_mode); kills
# persist via the stair_enemy group + a per-floor key. Count seeded per stairwell
# (WorldState.stair_enemy_count) — usually 0-1, occasionally a couple, which is naturally
# a tougher crossing.


# Kept only so the approach-warning loop in _process has a list to read (empty — stair
# enemies are ordinary enemies now, no special approach cue).
var _horde_warn_targets: Array = []


# --- Stairwell-shaft placement, derived from the visible staircase sprite ---
# The staircase art (353x443 tex) sits centred at ~(171, 348.6) left / (1179, …)
# right, scaled down to a ~80x115 world box: x[131,211], y[291,406], with the
# corridor standing line at 391. The x-band + top clip come straight from that
# sprite; the vertical SLICE + depth use the player's own transition constants
# (StairPan.DOWN_STAIR_APPROACH / DOWN_SHRED_FOOT / DOWN_DEPTH_SCALE) — no invented
# slice numbers. BOB_AMP is only how far it drifts while waiting (motion, not slice).
const STAIR_BOB_AMP := 10.0          # how far the waiting enemy drifts up/down its spot
# The origin y at which a stair enemy STANDS so its FEET rest exactly on the corridor
# floor line (measured: player + normal-zombie collision-bottom = 419; the zombie
# collision bottom is origin+49, so origin 370 puts feet on 419). Emerging straight to
# this means no floor-collision snap when its body collision turns back on — that snap
# was the rubber-band, and origin 388 (feet 437) sat it 18px below everyone.
const STAIR_STAND_Y := 370.0
# The DOWN-shaft slice: EXACTLY the top of the yellow first step (the stair art's lip, design row 105 = world 396 — sprite
# top 262 + EXT 29 + 105), the same line the player's own descent is cut on (386 − DOWN_STAIR_APPROACH 10 + DOWN_SHRED_FOOT 20).
# Owner round 31i: at 400 (a by-eye 30) the enemy's body drew over the front of the step — "appearing from in front of the
# step"; on the step's top edge it rises from behind it, up the stairs. stair_visuals_test reads the lip from the texture.
const STAIR_DOWN_CUT_Y := 396.0
const STAIR_DOWN_CUT_DROP := STAIR_DOWN_CUT_Y - STAIR_STAND_Y   # 26 — cut_y = STAIR_STAND_Y + this
# UP stairwells (owner round 31k — "test enemy and player heights at the top of the yellow staircases… do they reach and clip
# beyond the ceiling"): an enemy waiting up the visible flight stands ON it — its feet never above the top step (world 419 −
# StairPan.UP_TURN_HEIGHT = 331), bob included — and anything of it above the stair opening's top (the lintel line, the stair
# sprite's top 262) is clipped: up there the flight runs on behind the wall. Stacked ones bunch STAIR_UP_STACK apart.
const STAIR_FEET_BELOW_ORIGIN := 49.0      # the standard zombie: collision bottom = origin + 49 (docs/Y_PLANES.md)
const STAIR_UP_STACK := 18.0
const STAIR_OPENING_TOP := 262.0           # the stair art's top edge (= stair_pan.VAULT_OPENING_TOP), just under the lintel


## The memory key of a staircase's i-th enemy: per CHOKE (the staircase), not per floor (round 33).
static func stair_enemy_key(choke: int, i: int) -> String:
	return "choke%d:stairwell:%d" % [choke, i]


## Is this staircase enemy still on the stairs / on `floor_num` (true), or did it step off onto the OTHER floor (false)? Its
## memory (written when it steps off and the player leaves) names the floor; a live node elsewhere in the tree that has already
## stepped off (the floor you're panning FROM) counts too.
func stair_enemy_here(key: String, floor_num: int) -> bool:
	var rec = WorldState.zombie_positions.get(key, null)
	if rec is Dictionary and int(rec.get("floor", floor_num)) != floor_num:
		return false
	for z in get_tree().get_nodes_in_group("stair_enemy"):
		if z.spawn_key == key and not z.is_dead and not is_ancestor_of(z) and not z.stair_mode:
			return false
	return true


static func stair_up_rest_min() -> float:
	return 419.0 - StairPan.UP_TURN_HEIGHT - STAIR_FEET_BELOW_ORIGIN + STAIR_BOB_AMP


## Where the i-th enemy up an UP flight waits (`roll` = how far up the flight, 30..45 px): stacked STAIR_UP_STACK apart, clamped
## so even at the top of its bob its feet are on the top step.
static func stair_up_rest(i: int, roll: float) -> float:
	return maxf(STAIR_STAND_Y - (roll + float(i) * STAIR_UP_STACK), stair_up_rest_min())


func _stair_art_box(on_left: bool) -> Dictionary:
	# The visible staircase sprite's world box (Hallway_Staircase_* when the side
	# goes DOWN, Lobby_* when it goes UP — exactly one is visible per side, set by
	# _apply_stair_visuals just before this runs). Returns {} if neither is found.
	var names: Array = ["HallwayStaircaseLeft", "LobbyLeft"] if on_left \
		else ["HallwayStaircaseRight", "LobbyRight"]
	for n in names:
		var s := get_node_or_null(n) as Sprite2D
		if s != null and s.visible and s.texture != null:
			var hw: float = s.texture.get_width() * absf(s.scale.x) * 0.5
			var hh: float = s.texture.get_height() * absf(s.scale.y) * 0.5
			return {
				"center_x": s.global_position.x,
				"half_w": hw,
				"top_y": s.global_position.y - hh,
				"is_up": String(n).begins_with("Lobby"),   # Lobby_* = UP stairwell (visible steps)
			}
	return {}


func _spawn_stair_enemies(floor_num: int, as_scenery: bool = false) -> void:
	# Seed standard zombies ONTO the staircases as part of the floor's normal enemy
	# population (NOT a hazard). Count per stairwell from WorldState.stair_enemy_count —
	# usually 0-1, occasionally a couple (a tougher crossing, emergent). Each waits sliced
	# in the shaft and rises to emerge onto the corridor when the player nears (enemy.
	# enter_stairwell_mode), then is an ordinary attackable chaser. Kills persist via a
	# stable per-floor key (stair_enemy group).
	#
	# as_scenery=true: spawned into a PASSIVE pan backdrop so the destination's stair
	# enemies SCROLL INTO VIEW during the seamless pan instead of popping in at the commit.
	# They're frozen (physics off) + tagged pan_scenery; go_live wakes them via
	# _wake_scenery_zombies (physics on) rather than re-spawning. Their world-space slice
	# tracks the backdrop's offset each frame in the enemy's _process, so the shaft cut
	# stays aligned while the floor is offset during the pan.
	var zombie_scene = preload("res://scenes/enemy_zombie_standard.tscn")
	for tname in _BARRICADE_TRIGGERS:
		var t = get_node_or_null(tname)
		if t == null or t.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var choke: int = floor_num + int(_BARRICADE_TRIGGERS[tname])
		var count: int = WorldState.stair_enemy_count(choke)
		if count <= 0:
			continue
		var on_left: bool = t.global_position.x < 600.0
		var is_up: bool = _stair_art_box(on_left).get("is_up", false)
		# Centre on the stair TRIGGER — the exact x the player snaps to (the authoritative
		# middle of the staircase), not the art texture's centre.
		var shaft_x: float = t.global_position.x
		var cut_y: float = STAIR_STAND_Y + STAIR_DOWN_CUT_DROP
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(WorldState.master_seed) + "stairenemy" + str(choke) + str(WorldState.current_run))
		# Spawn topmost-first so the lowest (nearest) is added last and draws on top.
		for i in range(count - 1, -1, -1):
			# ONE population per STAIRCASE (owner round 33 — "This enemy was on the stairs as I came down… I should not have
			# been able to come downstairs"): the floor above sees it lurking down the shaft, the floor below standing up the
			# flight — the same enemy, one key per (choke, slot), so killing it from either floor kills it on both, and one
			# that STEPPED OFF onto a floor (its memory says which) isn't still on the stairs for the other one.
			var key := stair_enemy_key(choke, i)
			var legacy := "%d:stairwell:%d:%d" % [floor_num, choke, i]      # pre-round-33 saves
			if WorldState.killed_zombies.has(key) or WorldState.killed_zombies.has(legacy):
				continue
			if WorldState.followed_away.has(key) or WorldState.followed_away.has(legacy):
				continue   # this one left the floor following the player — no duplicate
			if not stair_enemy_here(key, floor_num):
				continue   # it stepped off the stairs onto the OTHER floor
			# Stack them up the shaft: each one a bit further up/deeper than the last, so a
			# couple on one staircase read as bunched on the steps rather than overlapping.
			var step_off: float = float(i) * 30.0
			var rest_y: float
			if is_up:
				rest_y = stair_up_rest(i, rng.randf_range(30.0, 45.0))      # up the visible steps, never past the top one
			else:
				rest_y = cut_y + rng.randf_range(28.0, 44.0) + step_off            # down in the dark shaft
			var z = zombie_scene.instantiate()
			z.global_position = Vector2(shaft_x + rng.randf_range(-4.0, 4.0), rest_y)
			z.spawn_key = key
			z.set_meta("stair_floor", floor_num)     # remembered on THIS floor once it steps off (WorldState.record_zombie)
			z.add_to_group("stair_enemy")
			# Seeded disposition: EAGER rouses at the normal range; PASSIVE only when the
			# player is right on it — so not every stairwell enemy always comes at you.
			z.stair_eager = (rng.randi() % 2 == 0)
			var foot := get_node_or_null(str(tname).replace("_down_", "_up_")) as Node2D       # these same stairs as the floor below has them
			if not is_up and foot != null:
				z.stair_foot_x = foot.position.x                 # killed down the shaft, its body lies there
			add_child(z)
			# A zombie met before (memory) already emerged on an earlier visit — bring it
			# back as an ORDINARY floor zombie, never re-caged in the shaft and never mid-
			# air: re-ground it on the stand line and start it passable so it can't lodge
			# the player on arrival. Only a FRESH one starts up on the steps.
			var restored = WorldState.apply_saved_zombie(z)
			if restored:
				z.global_position.y = STAIR_STAND_Y
				z.base_walk_y = STAIR_STAND_Y
				z.stair_mode = false
				z.set_collision_layer_value(1, true)
				z.set_collision_mask_value(1, true)
				if z.has_method("_make_passable_to_player"):
					z._make_passable_to_player()
			else:
				z.enter_stairwell_mode(rest_y, STAIR_STAND_Y, STAIR_BOB_AMP, cut_y, on_left, is_up, STAIR_OPENING_TOP)
			if as_scenery:
				# Frozen scenery in the pan backdrop: visible + sliced, but no AI (it must not
				# rouse while the player is still a floor away). go_live wakes it. Collision
				# already off for a shaft enemy; _make_inert records/leaves it, _restore_dormant
				# keeps it. A restored (grounded) one gets its collision stripped by _make_inert.
				z.add_to_group("pan_scenery")
				z.set_physics_process(false)


# One resident follower per floor, remembered under this key so it persists across
# non-stair exits (an apartment/elevator trip) like any other floor zombie.
# A follower's resident memory key on the floor it landed on. UNIQUE per enemy (its origin seed
# slot): it used to be one key per FLOOR, so a second follower landing where the first had been
# killed inherited the kill record and silently vanished on your return (and two living ones
# shared one memory slot). Old saves' bare "followerR:<floor>" still restores.
func _follower_res_key(floor_num: int, origin: String = "") -> String:
	return "followerR:%d" % floor_num if origin == "" else "followerR:%d:%s" % [floor_num, origin]


func _spawn_follower(floor_num: int) -> void:
	# Two ways a follower appears on this floor:
	#   1. It CHASED the player down the stairs — the SAME node, parked on root in transit
	#      (WorldState.follower_node). Re-home it HERE, but it is still on its way: it waits, frozen and hidden, for
	#      `follow_due` seconds of this floor's time (WorldState.stair_follow_delay: "so you think you're safe and then it
	#      comes. Not immediately" — owner 2026-12-03), then `_emerge_follower` lets it out of the ARRIVAL stairwell,
	#      locked on (the "one connected building" feature).
	#   2. It was already RESIDENT here and the player left/returned by a non-stair route
	#      (apartment/elevator): restore it from memory as an ordinary floor zombie.
	# Both persist under _follower_res_key so the enemy is remembered floor-to-floor.
	if WorldState.follower_node != null and is_instance_valid(WorldState.follower_node):
		var z = WorldState.follower_node
		var res_key := _follower_res_key(floor_num, str(z.follow_origin))
		WorldState.follower_node = null
		var arrived_left: bool = WorldState.stair_spawn_side != "right"
		# The active stairwell trigger on the side the player arrived on (its return path).
		var t = null
		for suffix in ["up", "down"]:
			var tn := "stair_%s_%s_trigger" % ["left" if arrived_left else "right", suffix]
			var cand = get_node_or_null(tn)
			if cand != null and cand.process_mode != Node.PROCESS_MODE_DISABLED:
				t = cand
				break
		var shaft_x: float = t.global_position.x if t != null else (188.0 if arrived_left else 1162.0)
		var is_up: bool = _stair_art_box(arrived_left).get("is_up", false)
		# Re-home THE SAME node into this floor (it was parked on the tree root). It stays inert (`_in_transit`: hidden, frozen,
		# out of every group, so nothing on this floor sees or touches it) and is freed WITH the floor if it is never let out.
		var p = z.get_parent()
		if p != null:
			p.remove_child(z)
		add_child(z)
		z.spawn_key = res_key                  # resident here now (persists via memory)
		z.global_position = Vector2(shaft_x, STAIR_STAND_Y)
		z.follow_due = WorldState.stair_follow_delay(floor_num, str(z.follow_origin))
		_follower_wait = {"node": z, "floor": floor_num, "left": arrived_left, "up": is_up, "x": shaft_x}
		return

	# No live node in transit — restore a resident follower if one is remembered here and
	# it isn't dead. Ordinary floor zombie (already on the corridor; no emerge).
	WorldState.follower_node = null
	var legacy := _follower_res_key(floor_num)
	var prefix := legacy + ":"
	for k in WorldState.zombie_positions.keys():
		var res_key := str(k)
		if res_key != legacy and not res_key.begins_with(prefix):
			continue
		if WorldState.killed_zombies.has(res_key):
			continue
		var r = preload("res://scenes/enemy_zombie_standard.tscn").instantiate()
		r.spawn_key = res_key
		r.is_follower = true
		r.follow_origin = res_key.substr(prefix.length()) if res_key.begins_with(prefix) else ""
		r.add_to_group("stair_enemy")
		add_child(r)
		WorldState.apply_saved_zombie(r)           # restore its remembered spot + hp
		r.global_position.y = STAIR_STAND_Y         # grounded on the floor line, never mid-air
		r.base_walk_y = STAIR_STAND_Y
		r.stair_mode = false
		r._make_passable_to_player()


## The follower on its way to you (`_spawn_follower`): its delay counts down only while this floor is the one you are ON and you are free to walk it (not dying, not mid-stairs), then it comes out of the stairwell.
func _tick_follower(delta: float, player: Node) -> void:
	if _follower_wait.is_empty():
		return
	var z = _follower_wait.get("node")
	if z == null or not is_instance_valid(z):
		_follower_wait = {}
		return
	if _built_floor != WorldState.current_floor or player.get("is_dead") == true or player.get("is_dying") == true or player.get("is_cutscene") == true:
		return
	z.follow_due -= delta
	if z.follow_due <= 0.0:
		_emerge_follower()


## Its time is up: out of the stairwell it followed you to, locked on - what `_spawn_follower` used to do the instant you arrived (owner 2026-12-03: "so you think you're safe and then it comes").
func _emerge_follower() -> void:
	var wait: Dictionary = _follower_wait
	_follower_wait = {}
	var z = wait.get("node")
	if z == null or not is_instance_valid(z):
		return
	_emerge(z, float(wait["x"]), bool(wait["left"]), bool(wait.get("up", false)))
	if WorldState.follower_streak >= 3:
		HUD.show_feedback("It's still on you — %d floors and counting." % WorldState.follower_streak)


## Let a hidden, parked enemy out of a stairwell of this floor, locked on (the follower; one that went the long way round).
func _emerge(z: Node, x: float, on_left: bool, is_up: bool) -> void:
	var cut_y: float = STAIR_STAND_Y + STAIR_DOWN_CUT_DROP
	var rest_y: float = (STAIR_STAND_Y - 42.0) if is_up else (cut_y + 42.0)
	z.end_follow_transit()                 # un-freeze, re-group, refresh player ref
	z.global_position = Vector2(x, rest_y)
	z.enter_stairwell_mode(rest_y, STAIR_STAND_Y, STAIR_BOB_AMP, cut_y, on_left, is_up, STAIR_OPENING_TOP)
	z.alert_timer = 99999.0                # locked on — it chose to follow you
	z._stair_react_timer = 0.0             # (its delay is spent: out it comes)
	z._stair_phase = "rise"
	var spr = z.get_node_or_null("AnimatedSprite2D")
	if is_up and spr != null:
		spr.modulate.a = 0.0
		create_tween().tween_property(spr, "modulate:a", 1.0, FOLLOW_EMERGE_FADE)
	EnemyVoice.arrive(z, 0.86)             # the tell: its voice from the stairwell, a notch lower, so you hear it arrive


# --- The long way round (scripts/flank.gd) ---
var _long_wait: Array = []                  # [{node, t, x, left, up}]: gone into one stairwell, not yet out of the other
const LONG_OUT_CLEAR := 130.0               # it waits in the stairwell while the player stands this close to its mouth: it never comes out on top of them


## The x of both stairwells of this LIVE floor when a body can walk through both, {} when either is barricaded or missing.
func flank_stairs() -> Dictionary:
	if passive or _built_floor != WorldState.current_floor or WorldState.is_stair_blocked(_built_floor) or WorldState.is_stair_blocked(_built_floor + 1):
		return {}
	var out := {}
	for s in ["left", "right"]:
		for way in ["up", "down"]:
			var t = get_node_or_null("stair_%s_%s_trigger" % [s, way])
			if t != null and t.process_mode != Node.PROCESS_MODE_DISABLED:
				out[s] = t.global_position.x
	return out if out.size() == 2 else {}


## `z` has walked into the stairwell at `from_x`: it goes dark there and comes out of the other one Flank.LONG_DELAY seconds later.
func take_long_way(z: Node2D, from_x: float) -> void:
	var stairs := flank_stairs()
	if stairs.is_empty():
		return
	var to_left: bool = from_x == float(stairs["right"])
	var x: float = float(stairs["left"] if to_left else stairs["right"])
	z.begin_long_way(Vector2(x, STAIR_STAND_Y))
	_long_wait.append({"node": z, "t": randf_range(Flank.LONG_DELAY.x, Flank.LONG_DELAY.y), "x": x, "left": to_left,
		"up": bool(_stair_art_box(to_left).get("is_up", false))})


func _tick_long_way(delta: float, player: Node) -> void:
	if _long_wait.is_empty() or _built_floor != WorldState.current_floor or player.get("is_dead") == true or player.get("is_dying") == true or player.get("is_cutscene") == true:
		return
	for w in _long_wait.duplicate():
		if not is_instance_valid(w["node"]):
			_long_wait.erase(w)
			continue
		w["t"] -= delta
		if w["t"] > 0.0 or absf(player.global_position.x - float(w["x"])) < LONG_OUT_CLEAR:
			continue
		_long_wait.erase(w)
		_emerge(w["node"], w["x"], w["left"], w["up"])
		w["node"].remove_from_group("stair_enemy")      # (a resident of this corridor, not one of the stairwell's own)


## You left this floor before the follower's time was up (any way: stairs, a door, the lift, dying): it is not lost - it is a resident of this floor, standing at the stairwell it was coming out of,
## remembered under its own key and restored by `_spawn_follower` (its second way) when you come back.
func _leave_pending_follower() -> void:
	if _follower_wait.is_empty():
		return
	var wait: Dictionary = _follower_wait
	_follower_wait = {}
	var z = wait.get("node")
	if z == null or not is_instance_valid(z) or not is_instance_valid(WorldState):
		return
	WorldState.record_zombie(z, Vector2(float(wait["x"]), STAIR_STAND_Y))       # (its own _exit_tree skips recording while it is a follower in transit: this is the record)


# How close (px) to a horde stairwell the first-approach warning fires. The
# "primed" gate means it only fires on an actual approach FROM a distance, not
# when you spawn straight onto a horde stairwell (you can already see that one).
const APPROACH_WARN_DIST := 400.0
# Only HORDE stairwells warn on approach — a barricade shows nothing until you
# get close and see the crates (owner's call). Fire will warn here too when built.
func _process(delta: float) -> void:
	var player = get_node_or_null("Player")
	if player == null:
		return
	_tick_follower(delta, player)
	_tick_long_way(delta, player)
	var floor_num: int = setup_floor if setup_floor >= 0 else WorldState.current_floor
	# Horde approach warning (first time, from a distance).
	for target in _horde_warn_targets:
		var dist: float = absf(player.global_position.x - float(target["x"]))
		if not bool(target["primed"]):
			if dist > APPROACH_WARN_DIST:
				target["primed"] = true
			continue
		if dist <= APPROACH_WARN_DIST and not WorldState.hazard_warned(floor_num, target["side"]):
			WorldState.mark_hazard_warned(floor_num, target["side"])
			_warn_hazard("Wait — I can hear them ahead. The stairwell's crawling with them. Careful now.")
	# The journal map's memory of this corridor (who is standing in it) — every couple of seconds, LIVE floors only (a pan backdrop never calls
	# _process with a player of its own, and `passive` floors return before any of this).
	_sight_acc += delta
	if _sight_acc >= SIGHT_EVERY:
		_sight_acc = 0.0
		WorldState.note_floor_sight(_built_floor, self)
	# Fire memory: snapshot the fire's spread PERIODICALLY (not only in _exit_tree),
	# keyed by the floor THIS scene built. _exit_tree alone proved unreliable across a
	# stair transition (the fire came back empty), so we also keep a fresh snapshot on
	# a short cadence — leaving the floor any way keeps a ≤0.6s-old, correctly-keyed
	# copy, which _spawn_fire re-imports on return.
	if _fire_field != null and is_instance_valid(_fire_field):
		_fire_save_acc += delta
		if _fire_save_acc >= 0.6:
			_fire_save_acc = 0.0
			WorldState.set_fire_cells(_built_floor, _fire_field.export_state(), _fire_field.stage)
			_note_fire_scars(_built_floor)
	# Fire damage: a LIGHT fire can always be run through, for a toll (WorldState "FIRE DAMAGE", burn_clock.gd). A BLAZE cannot be crossed at all: the player holds
	# themselves at its edge (Player._hold_at_blaze -> FireField.hold).
	if _fire_field != null and player.has_method("receive_burn"):
		_fire_line_cd = maxf(_fire_line_cd - delta, 0.0)
		if _burn_clock.tick(delta, _fire_field.fire_hot_at(player.global_position.x), player):
			_say_fire_line()
		# Smoke = ATMOSPHERE ONLY now. A fire fills the air with a gradually thickening,
		# slightly washed-out haze — no crouch, no choke damage, no world-space smoke
		# clouds (proper smoke art is coming). The fire itself is the threat. Strength
		# eases up with how much of the floor is alight; the HUD lerps it in, so it
		# builds gradually rather than snapping on.
		if HUD.has_method("set_smoke_fog"):
			# Haze lingers while the floor still SMOULDERS (doused or charred), not only
			# while it's actively burning — a burnt-out floor stays smoky.
			var smoky: bool = _fire_field.any_burning() or _fire_field.has_smoulder()
			HUD.set_smoke_fog(smoky, clampf(_fire_field.smoke_intensity(), 0.0, 1.0))
		# Enemies standing in the flames CATCH FIRE: a flame overlay + DOUBLE-damage
		# attacks. They go out the moment they step clear.
		for z in get_tree().get_nodes_in_group("zombie"):
			# Only THIS floor's own enemies: the fire test is x-only, and during a stair pan the
			# neighbouring floor's frozen scenery hangs under this scene too — it was burning.
			if WorldState.owning_scene_root(z) != self:
				continue
			# A DEAD corpse doesn't burn — clear any flame it still carries (so the fire
			# vanishes the instant it dies) and never re-light it while it lingers.
			if ("is_dead" in z) and z.is_dead:
				if ("on_fire" in z) and z.on_fire:
					z.on_fire = false
				continue
			var z_inflame: bool = _fire_field.fire_hot_at(z.global_position.x)
			if "on_fire" in z:
				z.on_fire = z_inflame
			# Fire damages enemies too — stand one in the flames and it burns down and
			# dies, same as the player would (driven here, where we know the fire).
			if z_inflame and z.has_method("burn_tick"):
				z.burn_tick(delta)
		# Door-frame flames are separate decals; clear each the moment the corridor fire
		# beside its door is doused, so no fire is left stacked by a door once it's out.
		# Only THIS floor's own decals (the group is global; a pan may hold two floors).
		for df in get_tree().get_nodes_in_group("door_fire"):
			if df.get_parent() == self and not _fire_field.burning_near(df.global_position.x, 44.0):
				df.queue_free()
		# The moment the WHOLE floor's fire is out (not just a path doused), it's
		# dealt with: record it cross-run so it can't re-ignite/escalate, and let
		# a sheltering merchant finally come out. A path-spray leaves cells burning,
		# so it does NOT count — ignore the fire and it comes back worse next run.
		if _fire_was_burning and not _fire_field.any_burning():
			_fire_was_burning = false
			WorldState.mark_fire_dealt_with(floor_num)
			if _merchant_pending_fire:
				_merchant_pending_fire = false
				_do_spawn_merchant()
				HUD.show_feedback("The fire's out — the merchant steps out to trade.")

	# Merchant sheltering behind the elevator doors while the floor burns: a one-time,
	# NON-interrupting line as the player nears the elevator, so the shut doors read as
	# the merchant's choice ("put the fire out first"), not a bug.
	if _merchant_pending_fire and not _merchant_shelter_line_shown \
			and absf(player.global_position.x - 1029.5) < 170.0:
		_merchant_shelter_line_shown = true
		HUD.show_dialogue("Not a chance — I'm not opening these doors with the floor on fire. Put it out and we'll trade.", "", false, 4.5, MERCHANT_LIFT_AT)

	_elevator_ride_process(player)


func _elevator_ride_process(player) -> void:
	# The corridor elevator is rideable once powered (3 fuses fitted at a maintenance
	# fuse box). On a MERCHANT floor the merchant has the car — the static Elevator
	# sprite is hidden and no ride is offered (they reclaimed it). Show an [E] Ride
	# prompt near the doors and cut to the interior on E.
	if _elevator_boarding:
		return
	if not lift_runs():
		HUD.hide_world_prompt(self)
		return
	var elevator = get_node_or_null("Elevator")
	if elevator == null or not elevator.visible:
		HUD.hide_world_prompt(self)
		return
	if absf(player.global_position.x - ELEVATOR_X) < ELEVATOR_RIDE_RANGE:
		HUD.show_world_prompt(self, "Lift (powered)  [{interact}] Ride", Vector2(ELEVATOR_X, 300.0))
		if Input.is_action_just_pressed("interact") and not TutorialManager.interact_guarded() and InteractArbiter.take(self):
			HUD.hide_world_prompt(self)
			_board_elevator(elevator)
	else:
		HUD.hide_world_prompt(self)


## The staff door (x 929), a fallen character's body and the lift's reach overlap: the NEAREST answers [interact], and exactly one does
## (`InteractArbiter`). The name is what the tests use.
func _maintenance_door_is_nearer(_player = null) -> bool:
	return InteractArbiter.beaten(self)


## An [interact] member (InteractArbiter): the powered lift's [E] Ride. A pan's backdrop floor never answers (its lift is not the player's).
func interact_ready() -> bool:
	if passive:
		return false
	var p = get_tree().get_first_node_in_group("player")
	return p != null and lift_answers_press(p)


func interact_x() -> float:
	return ELEVATOR_X


func interact_rank() -> int:
	return InteractArbiter.RANK_LIFT


## The lift will move: a staff room's box is charged, or the maintenance worker is holding this one on (quest 004).
func lift_runs() -> bool:
	return WorldState.can_ride_elevator() or QuestLift.ride_ready(WorldState.current_floor)


## True while the powered lift is offering [E] Ride to this player (what the maintenance door asks before it answers a press).
func lift_answers_press(player) -> bool:
	if _elevator_boarding or not lift_runs():
		return false
	var elevator = get_node_or_null("Elevator")
	if elevator == null or not elevator.visible:
		return false
	return absf(player.global_position.x - ELEVATOR_X) < ELEVATOR_RIDE_RANGE


var _elevator_boarding: bool = false
const ELEVATOR_TEX := preload("res://assets/Elevator.png")

func _board_elevator(elevator) -> void:
	# Immersion beat: the corridor doors slide open with a ding (like the merchant's),
	# THEN we cut to the interior — not an instant shift. Mirrors merchant.gd's door
	# tween (two halves of Elevator.png sliding apart + collapsing into the frame).
	_elevator_boarding = true
	_play_elevator_ding()
	var ex: float = elevator.global_position.x
	var ey: float = elevator.global_position.y
	elevator.visible = false
	# A dark interior behind the doors so the opening reveals the car's DEPTH (matching
	# the merchant's elevator, which draws the same recess behind its sliding doors).
	var interior := Polygon2D.new()
	interior.polygon = PackedVector2Array([Vector2(-29, -40), Vector2(29, -40), Vector2(29, 42), Vector2(-29, 42)])
	interior.color = Color(0.09, 0.09, 0.11)
	interior.global_position = Vector2(ex, ey)
	interior.z_index = 0
	add_child(interior)
	var dl := _make_door_half(Rect2(0, 0, 33, 88), Vector2(ex - 15.75, ey))
	var dr := _make_door_half(Rect2(33, 0, 33, 88), Vector2(ex + 15.75, ey))
	add_child(dl)
	add_child(dr)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dl, "position:x", ex - 29.0, 0.45)
	tw.tween_property(dr, "position:x", ex + 29.0, 0.45)
	tw.tween_property(dl, "scale:x", 0.06, 0.45)
	tw.tween_property(dr, "scale:x", 0.06, 0.45)
	await tw.finished
	await get_tree().create_timer(0.2, false).timeout
	Transition.to_scene("res://scenes/elevator_interior.tscn")


func _make_door_half(region: Rect2, pos: Vector2) -> Sprite2D:
	var d := Sprite2D.new()
	d.texture = ELEVATOR_TEX
	d.region_enabled = true
	d.region_rect = region
	d.scale = Vector2(0.95454395, 0.95454395)
	d.global_position = pos
	d.z_index = 0
	return d


func _play_elevator_ding() -> void:
	var p := AudioStreamPlayer.new()
	p.stream = preload("res://assets/audio/elevator_ding.wav")
	p.volume_db = -5.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _warn_hazard(text: String) -> void:
	# A brief beat: freeze, show the player's warning, resume. The timer runs while
	# paused (process_always), so it always unfreezes.
	get_tree().paused = true
	HUD.show_dialogue(text)
	await get_tree().create_timer(0.7, true).timeout
	if not PauseMenu.visible:              # (Esc during the beat: the game stays paused under the menu, which resumes it itself)
		get_tree().paused = false


const FLOOR_LIGHTING := preload("res://scripts/floor_lighting.gd")
const STAIR_WINDOW := preload("res://scripts/stair_window.gd")
var _floor_lights = null               # the floor's wall-sconce PointLight2D rig, or null

const BLAZE_LANDING := 90.0            # px of corridor beside the arrival stairs a blaze never takes
const FIRE_FIELD := preload("res://scripts/fire_field.gd")
var _fire_field = null                 # the floor's fire, or null
var _burn_clock := BurnClock.new()
var _fire_save_acc: float = 0.0        # throttles the periodic fire-memory snapshot
var _sight_acc: float = 0.0            # …and the map's memory of who stands in the corridor
const SIGHT_EVERY := 2.0
var _fire_was_burning: bool = false    # to catch the moment the floor's fire goes out
# Throttle the player's fire voice lines so they don't spam every damage tick.
var _fire_line_cd: float = 0.0
const FIRE_LINE_COOLDOWN := 3.5
const FIRE_LINES := ["Agh! Burning!", "The flames — argh!", "It's burning me!", "Aah — too hot!"]


func _say_fire_line() -> void:
	if _fire_line_cd > 0.0:
		return
	_fire_line_cd = FIRE_LINE_COOLDOWN
	if HUD.has_method("show_speech"):
		HUD.show_speech(FIRE_LINES[randi() % FIRE_LINES.size()])
var _merchant_pending_fire: bool = false   # merchant is sheltering until the fire's out
var _merchant_shelter_line_shown: bool = false   # one-time "I won't come out" line per visit


func _fire_origin_for(floor_num: int) -> float:
	# The x the fire breaks out at (persisted once, so it stays put): 40% at the
	# DOWN stair (the way you're heading), 40% MID-hallway, 20% at your ARRIVAL
	# stair (spawn straight into it — panic). Resolves the seeded kind against this
	# floor's actual stair positions.
	if WorldState.fire_origin_x.has(str(floor_num)):
		return WorldState.get_fire_origin_x(floor_num)
	var down_x := 250.0
	var up_x := 950.0
	for tname in _BARRICADE_TRIGGERS:
		var t = get_node_or_null(tname)
		if t == null or t.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if int(_BARRICADE_TRIGGERS[tname]) == 0:
			down_x = t.global_position.x
		else:
			up_x = t.global_position.x
	var origin_x := 675.0
	match WorldState.fire_spawn_kind(floor_num):
		WorldState.FIRE_SPAWN_DOWN:
			origin_x = down_x
		WorldState.FIRE_SPAWN_ARRIVAL:
			origin_x = up_x
		_:
			origin_x = 675.0
	# Jitter the breakout point off the exact stair/mid anchors, seeded per floor, so
	# fires don't always sit at the same three spots (left stair / dead-centre / right
	# stair) floor after floor. Clamped to the walkable corridor.
	var jit := RandomNumberGenerator.new()
	jit.seed = hash(str(WorldState.fire_seed()) + "fireoriginjit" + str(floor_num))
	origin_x = clampf(origin_x + (jit.randf() - 0.5) * 240.0, 230.0, 1120.0)
	WorldState.set_fire_origin_x(floor_num, origin_x)
	return origin_x


## Vivianne's black cat on the corridor plane of some floors (owner round 37; scripts/cat_actor.gd). Only in her run, a seeded third of
## floors 1-29; live-only (go_live spawns it too) and idempotent. It is never in a combat group — it can't be hurt, and never dies.
func _spawn_cat(floor_num: int) -> void:
	if passive or get_node_or_null("Cat") != null:
		return
	if not CharacterStory.cat_on_floor(floor_num) or not preload("res://scripts/cat_actor.gd").art_present():
		return
	var cat = preload("res://scripts/cat_actor.gd").new()
	cat.name = "Cat"
	cat.position = Vector2(CharacterStory.cat_start_x(floor_num, WorldState.current_run), PLAYER_PLANE_Y + 33.0)
	add_child(cat)


func _spawn_floor_lighting(floor_num: int) -> void:
	# Real lighting from the WALL SCONCES: warm PointLight2D lamps on drawn fixtures (some flickering, some dead —
	# more dead the deeper/later you go) that cast actual pools through the ambient darkness
	# WorldState set. Idempotent — spawned in the passive backdrop too so lamps scroll in
	# with a stair pan; go_live guards against a double-spawn.
	if _floor_lights != null and is_instance_valid(_floor_lights):
		return
	_floor_lights = FLOOR_LIGHTING.new()
	_floor_lights.name = "FloorLighting"
	add_child(_floor_lights)
	_floor_lights.setup(floor_num)


const FLOOD_MIST := preload("res://scripts/flood_mist.gd")


## A floor the sprinklers flooded this run hangs in mist (scripts/flood_mist.gd).
func _spawn_flood_mist(floor_num: int) -> void:
	if not WorldState.is_floor_flooded(floor_num) or get_node_or_null("FloodMist") != null:
		return
	var mist := FLOOD_MIST.new()
	mist.name = "FloodMist"
	mist.setup(floor_num)
	add_child(mist)


func _spawn_fire(floor_num: int) -> void:
	# Hazard 3: fire on THIS floor (an outbreak origin, or a floor the blaze crept
	# onto across runs). Breaks out at its seeded origin (down/mid/arrival), and by
	# proximity has crept into nearby apartments — flames light at their doors.
	if not WorldState.is_stair_fire(floor_num):
		return
	var origin_x := _fire_origin_for(floor_num)
	var stage: int = WorldState.fire_intensity(floor_num)
	_fire_field = FIRE_FIELD.new()
	_fire_field.floor_num = floor_num
	_fire_field.stage = stage                                   # scales flame size + smoke
	_set_stair_fire(_fire_field)                                # the third plane: fire in the down stairwell
	add_child(_fire_field)
	var up_right: bool = WorldState.stair_down_side(floor_num) == "left"
	_fire_field.set_ways(SPAWN_RIGHT_BOTTOM.x if up_right else SPAWN_LEFT_BOTTOM.x, SPAWN_LEFT_TOP.x if up_right else SPAWN_RIGHT_TOP.x)
	if stage == WorldState.FIRE_BLAZE:
		# a blaze is a wall, so it never stands on the stairs you come down by: there is always ground to arrive on and a way back up
		if up_right:
			_fire_field.keep_clear(SPAWN_RIGHT_BOTTOM.x - BLAZE_LANDING, 1300.0)
		else:
			_fire_field.keep_clear(0.0, SPAWN_LEFT_BOTTOM.x + BLAZE_LANDING)
	match stage:
		WorldState.FIRE_CHARRED:
			_fire_field.char_all()                              # burnt-out husk — no active fire
		WorldState.FIRE_BLAZE:
			_ignite_blaze_patches(floor_num, origin_x)         # patches across the WHOLE floor
		_:
			_ignite_light_patch(floor_num, origin_x)           # a small, seeded patch at the origin
	# Fire spreading INTO apartments: light flames at each burning apartment's door
	# so the creep is visible (charred floors are already whole-floor char_all'd).
	if stage != WorldState.FIRE_CHARRED:
		for apt in [1, 2, 3, 4, 5]:
			if WorldState.is_apartment_burning(floor_num, apt):
				var ax: float = float(WorldState.APARTMENT_X[apt])
				_fire_field.ignite_span(ax - 22.0, ax + 22.0)
	# Restore the fire's SPREAD from a previous visit this run (so it doesn't reset
	# to the spawn pattern every time you step out and back in) — only a snapshot taken at
	# THIS stage (a different stage's spread would erase this one's pattern). NOT on a CHARRED
	# ruin — a run-3 origin is burnt out, and importing a stale burning snapshot from
	# an earlier level (a real problem when F2-cycling lv1/lv2 -> lv3 in one run) would
	# re-light the ruin. char_all wins; the next periodic snapshot rewrites it clean.
	if stage != WorldState.FIRE_CHARRED and WorldState.has_fire_cells(floor_num, stage):
		_fire_field.import_state(WorldState.get_fire_cells(floor_num))
	# Cap how far it may CREEP within the run. A run-1 LIGHT fire is ALLOWED to creep
	# — slowly (~15s/cell) — across a good chunk of the floor and toward nearby
	# apartments (it's problematic, but small enough to stay extinguishable); it just
	# never becomes the instant floor-wide wall a BLAZE is. A run-2+ BLAZE creeps
	# toward floor-wide (out of control). Escalation is across RUNS, not within one.
	# maxi(...) so a restored bigger state is never forced to shrink.
	var _cap: int = 26 if stage == WorldState.FIRE_BLAZE else 16
	_fire_field.spread_cap = maxi(_fire_field.burning_count(), _cap)
	_fire_was_burning = _fire_field.any_burning()
	_fire_field.refresh_lights()                 # its glows burn from the first frame (the floor's dark zones are laid next: scripts/dark_zones.gd)
	_tint_fire_doors(floor_num)


func _apply_fire_scars(floor_num: int) -> void:
	# Fire leaves its mark on the building: record where this floor's fire has burned (its cells,
	# burning or burnt out) and lay the matching soot + char over the corridor. The scars are
	# cross-run (WorldState.fire_scars), so a floor that burned earlier still shows it once the
	# fire's out or gone. Called after _spawn_fire in the live build, the passive pan backdrop
	# and go_live (guarded, so never twice).
	_note_fire_scars(floor_num)
	add_fire_scar_art(self, WorldState.fire_scar_zone(floor_num))


func _note_fire_scars(floor_num: int) -> void:
	if _fire_field == null or not is_instance_valid(_fire_field) or floor_num < 0:
		return
	var states: Array = _fire_field.export_state()
	for i in range(states.size()):
		if int(states[i]) != FIRE_FIELD.COOL:
			WorldState.note_fire_scar(floor_num, _fire_field.cell_x(i))


static func add_fire_scar_art(root: Node, zone: String) -> void:
	# tools/art/corridor.py fire_<zone>.png: soot up the walls and over the door heads, a black
	# ceiling, charred floor. Drawn right AFTER the Elevator — above the corridor art, the doors
	# and the elevator (soot climbs the door frames too) but below the staircases and everything
	# spawned at runtime (fire, lamps, corpses, drops; actors are z 1). Alpha-blended, so the
	# time-of-day darkness + lights treat it exactly like the wall under it.
	if zone == "" or root.get_node_or_null("CorridorFire") != null:
		return
	var path := "res://assets/corridor/fire_%s.png" % zone
	if not ResourceLoader.exists(path):
		return
	var art := Sprite2D.new()
	art.name = "CorridorFire"
	art.texture = load(path)
	art.centered = false
	art.position = CORRIDOR_ART_POS
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(art)
	var anchor = root.get_node_or_null("Elevator")
	if anchor != null:
		root.move_child(art, anchor.get_index() + 1)
	var signs = root.get_node_or_null("FloorSigns")          # the floor's signs stay readable over the soot
	if signs != null and signs.get_index() < art.get_index():
		root.move_child(signs, art.get_index())
	raise_signs_over_stairs(root)


func _ignite_light_patch(floor_num: int, origin_x: float) -> void:
	# LIGHT (a lv1 outbreak): a small patch AT the origin, but seeded per (floor, run)
	# so different floors light different cells (not the same fixed shape everywhere).
	var f = _fire_field
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.fire_seed()) + "firelight" + str(floor_num) + str(WorldState.current_run))
	var c0: int = f.cell_at(origin_x)
	f.ignite_span(f.cell_x(c0), f.cell_x(c0))          # the heart always catches
	# 1-3 nearby cells, chosen by the seed (shuffled offsets), so the patch stays SMALL
	# (total 2-4 cells) but its shape varies floor to floor instead of a fixed stamp.
	var offs := [-2, -1, 1, 2, 3, 4]
	for i in range(offs.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var tmp: int = offs[i]
		offs[i] = offs[j]
		offs[j] = tmp
	var extra: int = 1 + (rng.randi() % 3)             # 1..3 extra cells
	var added: int = 0
	for dc in offs:
		if added >= extra:
			break
		var ci: int = c0 + dc
		if ci >= 0 and ci < f.cell_count:
			f.ignite_span(f.cell_x(ci), f.cell_x(ci))
			added += 1


func _ignite_blaze_patches(floor_num: int, origin_x: float) -> void:
	# BLAZE (a lv2 fire): NOT one localised blob — a floor-WIDE scatter of burning
	# patches with gaps, so the whole corridor reads as ablaze. Seeded per (floor, run)
	# so the pattern is stable on re-entry but different floor to floor / game to game.
	var f = _fire_field
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.fire_seed()) + "fireblaze" + str(floor_num) + str(WorldState.current_run))
	# a guaranteed cluster at the breakout origin (its hottest heart)
	var oc: int = f.cell_at(origin_x)
	for dc in [-1, 0, 1]:
		var hi: int = oc + dc
		if hi >= 0 and hi < f.cell_count:
			f.ignite_span(f.cell_x(hi), f.cell_x(hi))
	# then patches marching across the ENTIRE floor, each a 1-2 cell clump with a
	# 1-2 cell gap after — ~60% of the corridor alight, scattered, never a solid wall.
	var i: int = 0
	while i < f.cell_count:
		if rng.randf() < 0.62:
			var plen: int = 1 + (rng.randi() % 2)
			for k in range(plen):
				var ci: int = i + k
				if ci >= 0 and ci < f.cell_count:
					f.ignite_span(f.cell_x(ci), f.cell_x(ci))
			i += plen + 1 + (rng.randi() % 2)
		else:
			i += 1 + (rng.randi() % 2)


func _tint_fire_doors(floor_num: int) -> void:
	# A burning apartment door glows hot; a charred one is blackened. (Loot is
	# separately suppressed for charred apartments in room.gd.)
	for apt in [1, 2, 3, 4, 5]:
		var door = get_node_or_null("apartment0" + str(apt))
		if door == null:
			continue
		if WorldState.is_apartment_charred(floor_num, apt):
			door.modulate = Color(0.32, 0.30, 0.30)
		elif WorldState.is_apartment_burning(floor_num, apt):
			door.modulate = Color(1.25, 0.85, 0.7)


const FIRE_DECAL := preload("res://scripts/fire_decal.gd")
const DOOR_FIRE_BASE_Y := 420.0        # floor line the door flames climb from


func _spawn_door_fire(floor_num: int) -> void:
	# The apartment behind a BURNING door is alight, so fire licks OUT around the door
	# FRAME — flames climbing each edge (folder 3), leaving the doorway itself clear so
	# the player can see and enter. Placed at z0 (behind the player). Charred floors are
	# dead — no flame.
	if WorldState.fire_intensity(floor_num) == WorldState.FIRE_CHARRED:
		return
	for apt in [1, 2, 3, 4, 5]:
		# Use the ACTIVE stage (doused-aware): a burning apartment licks flame around its
		# door frame, but one the player has put out this run shows none.
		if not (WorldState.apartment_active_fire_stage(floor_num, apt) in [WorldState.FIRE_LIGHT, WorldState.FIRE_BLAZE]):
			continue
		var door = get_node_or_null("apartment0" + str(apt))
		if door == null:
			continue
		var dx: float = door.global_position.x
		# A slim flame climbing each door-frame edge (our cleaned purchased flames, `edge_<v>` — the frame is
		# catching). NOT tall torch pillars flanking the door (that looked like a nightclub entrance); the doorway
		# itself stays clear so the door is visible and enterable. Variant + phase seeded per door so they differ.
		var names: Array = FireArt.variants("edge")
		if names.is_empty():
			continue
		_add_door_flame(str(names[(apt + floor_num) % names.size()]), dx - 25.0, 0.13 * float(apt), false)
		_add_door_flame(str(names[(apt + floor_num + 1) % names.size()]), dx + 25.0, 0.57 + 0.11 * float(apt), true)


func _add_door_flame(sheet_name: String, x: float, phase: float, flip: bool) -> void:
	var d = FIRE_DECAL.new()
	d.sheet_name = sheet_name
	d.phase = phase
	d.flip = flip
	d.z_as_relative = false
	d.z_index = 0                                                   # behind the player
	d.global_position = Vector2(x, DOOR_FIRE_BASE_Y)
	d.add_to_group("door_fire")                                     # so the extinguisher can clear it
	add_child(d)


func _frame_camera(player: Node) -> void:
	# Lock the view to the floor itself (see StairPan.apply_floor_camera): the
	# camera stops at the end walls instead of drifting past them into grey.
	if player == null:
		return
	var cam = player.get_node_or_null("Camera2D")
	var tm = get_node_or_null("TileMapLayer")
	if cam == null or tm == null:
		return
	StairPan.apply_floor_camera(cam, StairPan.floor_band(tm))


func _enable_stair_triggers(floor_num: int) -> void:
	# Which two of the four stair triggers are live is a PURE FUNCTION OF THE FLOOR
	# (WorldState.stair_down_side), NOT of how you arrived. A floor has its DOWN stair
	# on one fixed side and its UP stair on the other, so exactly those two triggers are
	# active and the descent zig-zags. This is arrival-independent ON PURPOSE: an empty
	# or stale stair_spawn_side used to leave ALL FOUR triggers live (the elevator/warp
	# desync bug) or the wrong two — deriving from the floor makes that impossible.
	var left_down = get_node_or_null("stair_left_down_trigger")
	var left_up = get_node_or_null("stair_left_up_trigger")
	var right_down = get_node_or_null("stair_right_down_trigger")
	var right_up = get_node_or_null("stair_right_up_trigger")
	if left_down == null or left_up == null or right_down == null or right_up == null:
		return
	var down_on_left: bool = WorldState.stair_down_side(floor_num) == "left"
	# Active pair = the DOWN trigger on the down side + the UP trigger on the up side.
	# The other two don't correspond to a real staircase on this floor, so disable them.
	left_down.process_mode = Node.PROCESS_MODE_ALWAYS if down_on_left else Node.PROCESS_MODE_DISABLED
	right_up.process_mode = Node.PROCESS_MODE_ALWAYS if down_on_left else Node.PROCESS_MODE_DISABLED
	right_down.process_mode = Node.PROCESS_MODE_DISABLED if down_on_left else Node.PROCESS_MODE_ALWAYS
	left_up.process_mode = Node.PROCESS_MODE_DISABLED if down_on_left else Node.PROCESS_MODE_ALWAYS

func _set_stair_fire(ff) -> void:
	# Confine the down-stairwell fire to the SHAFT box (centre, half-width) and keep the
	# corridor fire out of the whole stair zone [keep_lo, keep_hi]. _apply_stair_visuals has
	# already set which Hallway_Staircase_* (the DOWN art) is visible.
	var hl := get_node_or_null("HallwayStaircaseLeft") as Sprite2D
	var hr := get_node_or_null("HallwayStaircaseRight") as Sprite2D
	if hl != null and hl.visible:
		ff.set_stair_fire(146.0, 26.0, 100.0, 235.0)     # left shaft box x[120,172] (owner-confirmed); zone clear of corridor fire
	elif hr != null and hr.visible:
		ff.set_stair_fire(1203.0, 26.0, 1114.0, 1249.0)  # right shaft (mirror about corridor centre)
	else:
		ff.set_stair_fire(-1.0)


func _apply_stair_visuals(floor_num: int) -> void:
	# WHICH staircase art each side shows.
	#
	# Art meaning (from where each is used): Lobby_* is the UP stairwell — the
	# lobby is the bottom of the building and can only go up. Hallway_Staircase_*
	# is the DOWN stairwell — floor 30 is the top and can only go down.
	#
	# This is a PURE FUNCTION OF THE FLOOR (WorldState.stair_down_side), matching the
	# triggers enabled by _enable_stair_triggers, so the art can NEVER disagree with the
	# triggers and NEVER depends on how you arrived. The old version derived it from the
	# mutable arrival vars, so a stale/wrong stair_spawn_side (warp on even floors, an
	# empty value from the elevator) drew the wrong side descending — the building "lost
	# track" of which stair was which until an apartment round-trip re-derived it.
	var hl := get_node_or_null("HallwayStaircaseLeft") as Sprite2D
	var ll := get_node_or_null("LobbyLeft") as Sprite2D
	var hr := get_node_or_null("HallwayStaircaseRight") as Sprite2D
	var lr := get_node_or_null("LobbyRight") as Sprite2D
	if hl == null or ll == null or hr == null or lr == null:
		return
	var down_on_left: bool = WorldState.stair_down_side(floor_num) == "left"
	hl.visible = down_on_left           # Hallway_Staircase_Left = DOWN
	ll.visible = not down_on_left       # Lobby_Left = UP
	hr.visible = not down_on_left       # right is DOWN when down is NOT on the left
	lr.visible = down_on_left           # right is UP when down IS on the left
	# The city behind each stair window's glass (round 31j): the DOWN stair's wide window, the UP stair's sash. All four get one —
	# a sprite's visibility hides its window with it. Left / right look out on different stretches of the city.
	STAIR_WINDOW.attach(hl, "down", false, 0, true, floor_num)
	STAIR_WINDOW.attach(hr, "down", true, 1, true, floor_num)
	STAIR_WINDOW.attach(ll, "up", false, 0, true, floor_num)
	STAIR_WINDOW.attach(lr, "up", true, 1, true, floor_num)

	# NOTE: there is no front-layer occluder here, and adding one back is a
	# mistake. See _apply_stair_visuals's history / docs/STAIRWELL_LAYERS.md:
	# re-cutting the top of the staircase art and drawing it at z 2 draws the
	# DARK SHAFT over the corridor as a black box. The shredder hides the player,
	# not an occluder.


func _spawn_zombies(floor_num: int, as_scenery: bool) -> void:
	# Same seed either way, so a backdrop's zombies and the committed floor's
	# zombies are the SAME zombies in the same places — that's what makes them
	# scroll into view during the pan rather than pop in on arrival. The current_run
	# salt RESHUFFLES positions across the time skip (a fresh infestation each run)
	# while staying identical between a backdrop and its live commit within one run.
	var floor_rng = RandomNumberGenerator.new()
	floor_rng.seed = (WorldState.master_seed ^ (floor_num * 2246822519) ^ (WorldState.current_run * 40503)) & 0xFFFFFFFF
	var zombie_count = WorldState.get_floor_zombie_count(floor_num)
	var zombie_scene = preload("res://scenes/enemy_zombie_standard.tscn")
	# A pried crossing dumps you onto a floor whose dead have gathered at the
	# stairwell you just tore open: cluster this floor's horde by the arrival
	# stairs and rouse them (below), instead of the usual even corridor spread.
	var pried_arrival: bool = (not as_scenery) and WorldState.pending_pry_arrival_floor == floor_num
	# Cross-floor noise pull: loud noise you made near this floor's stairwell has
	# roused the dead SEEDED NEAR that same stairwell (only them). They keep their
	# seeded spots (so kill/memory keys stay stable) but wake and converge.
	var stair_pull: bool = (not as_scenery) and not pried_arrival and WorldState.has_stair_pull(floor_num)
	var arrived_left: bool = WorldState.stair_spawn_side != "right"
	var pull_near_x: float = 265.0 + WorldState.STAIR_PULL_NEAR if arrived_left else 1105.0 - WorldState.STAIR_PULL_NEAR
	# Keep clear of both stairwells (the corridor runs 115..1235): a zombie spawned
	# behind the stair art was effectively invisible until it moved.
	var positions: Array
	if pried_arrival:
		# The roused dead gather toward the stairwell you tore open, but not ON it: a band PRY_ARRIVAL_CLEAR px further along the corridor, so the first
		# one is seconds away (a standard walks 40 px/s) - time to take a breath, find your feet and shove (owner round 48i: "there was just no time to process").
		var band_min: float = 245.0 + PRY_ARRIVAL_CLEAR if arrived_left else 895.0 - PRY_ARRIVAL_CLEAR
		var band_max: float = 470.0 + PRY_ARRIVAL_CLEAR if arrived_left else 1105.0 - PRY_ARRIVAL_CLEAR
		positions = WorldState.get_zombie_positions(zombie_count, floor_rng, band_min, band_max, 388.0)
	else:
		positions = WorldState.get_zombie_positions(zombie_count, floor_rng, 265.0, 1105.0, 388.0)
	var rooted_at: Array = []
	for pos in positions:
		var key = str(floor_num) + ":" + str(snappedf(pos.x, 1.0)) + ":" + str(snappedf(pos.y, 1.0))
		if WorldState.killed_zombies.has(key):
			continue
		if WorldState.followed_away.has(key):
			continue   # this one left the floor following the player — don't respawn a copy
		if not PlantSites.keeps_clear(floor_num, pos.x):
			continue   # a Bulb stands here (scripts/plant_sites.gd): nothing is born inside it
		# Enemy VARIETY (docs/THREE_RUN_ARC.md): the escalation table decides this slot's
		# TYPE — standard / heavy / crawler / long-arm / spitter — by (floor band × run).
		# Deterministic per position, so a pan backdrop and its live commit pick the SAME type.
		var etype: String = EnemyVariants.dress(floor_num, key, WorldState.enemy_type_for(floor_num, key))
		var scene = ENEMY_SCENES.get(etype, zombie_scene)
		var zombie = scene.instantiate()
		# Spawn STANDING on the floor line (feet 419, this rig's own measured origin) — never at the
		# seed's 388 and rely on a physics step to lift it: any paused/first frame showed it 18px
		# sunk. The KEY keeps the seeded 388 so saved kills/memory still match.
		var stand: float = pos.x
		if etype == "zombie_overgrown":                      # it has taken root by a plant (the KEY keeps the seeded x)
			stand = EnemyVariants.stand_x(floor_num, pos.x, corridor_base_name(floor_num), CORRIDOR_ART_POS.x, rooted_at)
			rooted_at.append(stand)
		zombie.global_position = Vector2(stand, ENEMY_SETTLED_Y.get(etype, ZOMBIE_SETTLED_Y))
		zombie.spawn_key = key
		zombie.hp_floor = floor_num          # same HP whether you arrive by stairs or a fade
		if as_scenery:
			zombie.add_to_group("pan_scenery")
		add_child(zombie)
		# Living-enemy memory: a zombie met before comes back exactly where it was
		# left — facing, health and alert too — instead of its seeded spawn. Only
		# when it has NO memory does the scenery-settle below apply.
		var restored = WorldState.apply_saved_zombie(zombie)
		if as_scenery:
			# A live zombie spawns overlapping the floor and move_and_slide lifts
			# it to rest; a scenery zombie has no physics step, so it would stay
			# sunk ~18px and then visibly WARP up the moment the floor commits.
			# Place a FRESH one where the live one ends up (guarded by
			# building_floors_test); a restored one already carries a settled Y. Each type
			# rests on its OWN measured line (feet on 419 from a different origin per rig).
			if not restored:
				zombie.global_position.y = ENEMY_SETTLED_Y.get(etype, ZOMBIE_SETTLED_Y)
			# Visible, but no AI and no noise — it must not hunt the player, who
			# is still a whole floor away. Disabled AFTER add_child so the
			# zombie's own _ready can't turn its physics step back on.
			# _make_inert() strips its collision separately.
			zombie.set_physics_process(false)
		elif pried_arrival:
			# Roused by the racket you made levering through: aware and converging
			# on the stairwell instead of dozing in the corridor.
			zombie.alert_to_noise(12.0)
		elif stair_pull:
			# Only the dead seeded near the arrival stairwell heard you through it.
			var near_stair: bool = (arrived_left and pos.x <= pull_near_x) \
				or ((not arrived_left) and pos.x >= pull_near_x)
			if near_stair:
				zombie.alert_to_noise(12.0)
	# Both muster effects are one-shots: consume them so a later ordinary visit
	# to this floor spawns the plain, dozing corridor spread again.
	if pried_arrival:
		WorldState.pending_pry_arrival_floor = -1
	if stair_pull:
		WorldState.consume_stair_pull(floor_num)
	# Runs 2/3 may set ONE roaming corridor boss loose on this floor (scrolls in via
	# the pan backdrop too, so it doesn't pop at the commit).
	_spawn_corridor_boss(floor_num, as_scenery)
	# From floor 12 down a floor may be HELD by a Bulb, the rooted plant (scripts/plant_sites.gd).
	_spawn_bulb(floor_num, as_scenery)


var _survivors_built: bool = false     # the survivors are placed once per built floor (a backdrop's, then go_live's, are the same)


## The people still alive out in this corridor (scripts/survivor_plan.gd — seeded per floor + run, settled in
## WorldState.survivors): a defender holding the stairs or a door, a waiter by the lift. As a pan backdrop they
## are frozen scenery that scrolls into view with the floor and wakes at the commit (like the stair enemies).
func _spawn_survivors(floor_num: int, as_scenery: bool) -> void:
	if _survivors_built:
		return
	_survivors_built = true
	for rec in SurvivorPlan.corridor_records(floor_num):
		Survivor.spawn(self, rec, Survivor.FEET_CORRIDOR, -1.0, as_scenery)
		# A RESCUE: someone shouting for help — and the three dead walking at them (scenery too in a backdrop: frozen, scrolling in).
		if SurvivorPlan.rescue_status(rec) == "open" and not bool(rec.get("dead", false)):
			var at: float = float(rec.get("x", -1.0))
			if at < 0.0:
				at = float(rec.get("post", 600.0))
			SurvivorPlan.spawn_rescue_dead(self, rec, at, ZOMBIE_SETTLED_Y, 265.0, 1105.0, 1.0 if at < 685.0 else -1.0, floor_num, as_scenery)
	QuestLift.spawn_crowd(self, floor_num, ZOMBIE_SETTLED_Y, as_scenery)
	QuestWalk.lay(self, floor_num, as_scenery)


func _spawn_corridor_boss(floor_num: int, as_scenery: bool) -> void:
	# A tougher Big Zombie loose in the corridor (docs/THREE_RUN_ARC.md) — at most one,
	# seeded per (floor, run). It guards nothing so drops NO key, but drops better loot
	# (handled in enemy_zombie_big when is_corridor_boss). Same memory/settle/pan rules
	# as any big: killed persists, feet on 419 (origin 374), frozen scenery in a backdrop.
	if not WorldState.floor_has_boss(floor_num):
		return
	var key := "boss:%d:%d" % [floor_num, WorldState.current_run]
	if WorldState.killed_zombies.has(key) or WorldState.followed_away.has(key):
		return
	# A seeded mid-corridor x, clear of both stairwells (corridor runs ~115..1235).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(WorldState.master_seed) + "bosspos" + str(floor_num) + str(WorldState.current_run))
	var bx: float = rng.randf_range(360.0, 1000.0)
	if not PlantSites.keeps_clear(floor_num, bx):
		return                            # a Bulb stands there (scripts/plant_sites.gd): the floor's boss is not born inside it
	var boss = ENEMY_SCENES["zombie_big"].instantiate()
	boss.is_corridor_boss = true          # set BEFORE add_child so its _ready boosts it
	boss.global_position = Vector2(bx, BIG_ZOMBIE_SETTLED_Y)   # standing on the line from frame 0
	boss.spawn_key = key
	boss.hp_floor = floor_num
	if as_scenery:
		boss.add_to_group("pan_scenery")
	add_child(boss)
	var restored = WorldState.apply_saved_zombie(boss)
	if as_scenery:
		if not restored:
			boss.global_position.y = BIG_ZOMBIE_SETTLED_Y
		boss.set_physics_process(false)


func _spawn_bulb(floor_num: int, as_scenery: bool) -> void:
	# THE BULB (round 51e; scripts/plant_sites.gd, docs/ENEMY_MOVEMENT.md "The spitter - the plant"): the rooted plant that holds this floor's corridor, when the floor has one THIS run. Where it stands was decided
	# and kept the first time anything asked (so a pan backdrop and its live commit agree, and it does not move when the building shifts); its health and its kill are remembered like the boss's (spawn_key
	# "bulb:floor:run" - killed_zombies, zombie_positions). Frozen scenery in a backdrop; feet on 419 from its own origin (374) from frame 0.
	var bx: float = PlantSites.bulb_x(floor_num)
	if bx < 0.0:
		return
	var key: String = PlantSites.spawn_key(floor_num)
	if WorldState.killed_zombies.has(key):
		return                            # cut down: its husk lies where it stood (_spawn_corpses)
	var bulb = ENEMY_SCENES["zombie_bulb"].instantiate()
	bulb.global_position = Vector2(bx, ENEMY_SETTLED_Y["zombie_bulb"])
	bulb.spawn_key = key
	bulb.hp_floor = floor_num             # before add_child: its _ready reads it (the Servant's health on this floor, x2 + 6)
	if as_scenery:
		bulb.add_to_group("pan_scenery")
	add_child(bulb)
	var restored = WorldState.apply_saved_zombie(bulb)
	if as_scenery:
		if not restored:
			bulb.global_position.y = ENEMY_SETTLED_Y["zombie_bulb"]
		bulb.set_physics_process(false)


func _strip_junk() -> void:
	var tm = get_node_or_null("TileMapLayer")
	if tm != null:
		StairPan.strip_junk_rows(tm)


# Each CollisionObject2D this floor put dormant, with its ORIGINAL values, so a
# prefetched backdrop can be woken back to a fully live floor exactly as it was
# (see go_live). Empty on a live floor.
var _dormant: Array = []


func _make_inert() -> void:
	# A stacked neighbour floor is SCENERY. Once it's offset into real world space
	# its collision bodies and Area2D triggers would otherwise block/teleport the
	# player on the live floor, so strip all physics + interaction from it and
	# leave only what's drawn — recording each change so go_live can restore it.
	_dormant.clear()
	_disable_physics_recursive(self)


func _disable_physics_recursive(node: Node) -> void:
	if node is CollisionObject2D:
		var scenery := node.is_in_group("pan_scenery")
		_dormant.append({
			"node": node,
			"layer": node.collision_layer,
			"mask": node.collision_mask,
			"monitoring": node.monitoring if node is Area2D else false,
			"monitorable": node.monitorable if node is Area2D else false,
			"pickable": node.input_pickable,
			"process_mode": node.process_mode,
		})
		# Off every layer/mask: no blocking, no overlaps, no input picking.
		node.collision_layer = 0
		node.collision_mask = 0
		if node is Area2D:
			node.monitoring = false
			node.monitorable = false
		node.input_pickable = false
		# Scenery zombies keep processing so their idle animation still plays as
		# they scroll into view (their AI is already off via set_physics_process).
		if not scenery:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for child in node.get_children():
		_disable_physics_recursive(child)


func _restore_dormant() -> void:
	# Exact inverse of _make_inert: put every recorded property back to what it was
	# on the built floor, so a woken backdrop is indistinguishable from a floor
	# that spawned live.
	for e in _dormant:
		var n = e["node"]
		if not is_instance_valid(n):
			continue
		n.collision_layer = e["layer"]
		n.collision_mask = e["mask"]
		if n is Area2D:
			n.monitoring = e["monitoring"]
			n.monitorable = e["monitorable"]
		n.input_pickable = e["pickable"]
		n.process_mode = e["process_mode"]
	_dormant.clear()


func _wake_scenery_zombies() -> void:
	# Turn the pan backdrop's frozen scenery zombies into real ones: their
	# collision came back via _restore_dormant, so here just give them their AI
	# and drop the scenery tag. Step 1's memory already placed them correctly.
	for z in get_tree().get_nodes_in_group("pan_scenery"):
		if not is_ancestor_of(z):
			continue
		z.remove_from_group("pan_scenery")
		if z.has_method("wake"):
			z.wake()                    # a survivor's frozen backdrop copy (scripts/survivor.gd)
		else:
			z.set_physics_process(true)


# Wake a floor that was BUILT as a passive/inert backdrop into a fully live one,
# WITHOUT re-running _ready (so no current_scene-null crash). Restores everything
# _make_inert stripped, does the live-only setup the passive build skipped
# (merchant, camera stays with the caller), and re-derives the direction-
# dependent bits now that the arrival is final. The live player is reparented in
# by the caller before this runs.
func go_live() -> void:
	if not passive:
		return
	passive = false
	var floor_num = setup_floor if setup_floor >= 0 else WorldState.current_floor
	_built_floor = floor_num
	_restore_dormant()
	_apply_stair_visuals(floor_num)        # pure function of the floor — arrival-independent
	_enable_stair_triggers(floor_num)
	_wake_scenery_zombies()
	QuestBreach.call_out(self, floor_num)
	QuestBaby.call_out(self, floor_num)
	QuestWalk.arrive(self, floor_num, get_node_or_null("Player"))
	_spawn_survivors(floor_num, false)      # guarded — the backdrop already placed (and just woke) them
	# The PASSIVE backdrop build skipped every live hazard (they sit after the
	# `if passive: return` in _ready), so arriving via the seamless stair PAN left a
	# floor with NO fire / barricades / hordes — that was the "fire gone after stairs"
	# bug (apartments use the fade path, which runs the full _ready, so they were
	# fine). Spawn them here on adoption, same as a fresh build would. _spawn_fire
	# re-imports the saved spread, so the fire comes back exactly as it was left.
	_spawn_barricade_visuals(floor_num)
	# The passive backdrop already spawned the stair enemies as frozen scenery
	# (_wake_scenery_zombies just gave them their AI); only spawn fresh if it didn't.
	if not _stair_backdrop_built:
		_spawn_stair_enemies(floor_num)
	_spawn_follower(floor_num)
	if _fire_field == null:            # the passive backdrop already built the fire
		_spawn_fire(floor_num)
		_spawn_door_fire(floor_num)
	_spawn_flood_mist(floor_num)       # guarded
	_apply_fire_scars(floor_num)       # guarded — the backdrop already added its overlay
	_spawn_merchant(floor_num)
	WorldState.apply_time_tint(self, floor_num)   # a woken pan backdrop gets its ambient here
	_spawn_floor_lighting(floor_num)              # guarded — passive backdrop already built these
	_spawn_cat(floor_num)                         # live-only: it wanders, so the backdrop doesn't carry it
	# Journal/cross-run memory: arriving by STAIRS is the main way down, and it lands here, not
	# in the live _ready — so depth, the map's fog and enemy sightings must be recorded here too.
	_note_floor_arrival(floor_num)


func _note_floor_arrival(floor_num: int) -> void:
	# Live build AND stair-pan go_live both land here (see WorldState.note_floor_arrival).
	WorldState.note_floor_arrival(self, floor_num)
	if WorldState.is_floor_flooded(floor_num) and not WorldState.mist_said.has(str(floor_num) + ":" + str(WorldState.current_run)):
		WorldState.mist_said[str(floor_num) + ":" + str(WorldState.current_run)] = true
		HUD.show_speech("The fire's out. Can't see what's in here with me, though.", 4.0)


func _has_own_live_zombies() -> bool:
	return WorldState.scene_has_live_zombies(self)


static func close_door_behind(root: Node, door_x: float) -> void:
	# Coming back out of a flat: its door starts open and swings shut behind the player.
	if door_x == 0.0:
		return
	for c in root.get_children():
		if c.has_method("close_behind") and absf(c.global_position.x - door_x) < 6.0:
			c.close_behind()
			return


func _apply_doors(floor_num: int) -> void:
	for i in range(1, 6):
		var door = get_node_or_null("apartment0" + str(i))
		if door:
			door.apartment_id = str(floor_num) + "0" + str(i)
			door._apply_door_state()


func _place_elevator_kit(floor_num: int) -> void:
	# A wall fire-extinguisher by the elevator — but NOT on every floor. Like a real
	# building, some floors are missing one (seeded per floor), so the nearest canister may
	# be a floor or two away. A charred ruin is a dead husk — no kit. Persisted per (floor,
	# run) so it doesn't respawn after you take it.
	if WorldState.is_floor_charred(floor_num):
		return
	# Maintenance floors NEVER mount one — the door takes that wall. Clear any wall-mounted
	# extinguisher (y ~360) persisted here from before, even if a fire is on this floor;
	# it's on the player to go up/down for a canister.
	if WorldState.is_maintenance_floor(floor_num):
		for k in WorldState.world_drops.keys():
			var d = WorldState.world_drops[k]
			if int(d.get("floor", -1)) == floor_num and d.get("item_id", "") == "036" \
					and absf(float(d.get("y", 0.0)) - 360.0) < 8.0:
				WorldState.remove_world_drop(k)
		return
	# Repair: a floor first reached by the stair PAN is built while the PREVIOUS floor is still
	# the current scene, and add_world_drop used to stamp the canister with THAT scene's path —
	# so a floor 29 reached from the hallway (30) filed its extinguisher under hallway.tscn and
	# it never showed. Re-file any such wall canister under this scene.
	for k in WorldState.world_drops.keys():
		var wd = WorldState.world_drops[k]
		if int(wd.get("floor", -1)) == floor_num and wd.get("item_id", "") == "036" \
				and absf(float(wd.get("x", 0.0)) - 929.0) < 2.0 and absf(float(wd.get("y", 0.0)) - 360.0) < 2.0 \
				and str(wd.get("scene", "")) != scene_file_path:
			wd["scene"] = scene_file_path
	var key := str(floor_num) + ":" + str(WorldState.current_run)
	if WorldState.elevator_kit_placed.get(key, false):
		return
	WorldState.elevator_kit_placed[key] = true
	# This floor may simply not have one — like a real building. If not, no canister here.
	if not WorldState.floor_has_extinguisher(floor_num):
		return
	# Mounted on the wall to the LEFT of the elevator, halfway between apartment 01
	# (x 829) and the elevator (x 1029.5) → x 929; y 360 sits it up on the wall at
	# door height (world_drop draws the extinguisher prop; pickup is the usual walk-up).
	WorldState.add_world_drop("036", Vector2(929.0, 360.0), floor_num, {"scene": scene_file_path})


const MAINT_DOOR_SCENE := preload("res://scenes/door.tscn")
const MAINT_DOOR_X := 929.0       # the old extinguisher wall spot (between apartment 01 and the elevator)
const ELEVATOR_X := 1029.5        # the corridor elevator sprite (building_floors.tscn)
const MERCHANT_LIFT_AT := Vector2(1029.5, 363.0)   # where the merchant stands (its origin): their lines hang over this point, not over the player's head
const ELEVATOR_RIDE_RANGE := 80.0 # how close to the doors the [E] Ride prompt shows


func _spawn_maintenance_door(floor_num: int) -> void:
	# Every third floor gets a maintenance-room door in the wall between the elevator and
	# the right stairwell (where the extinguisher would otherwise mount). It's a plain,
	# always-open door that leads into maintenance.tscn — no lock/barricade.
	if not WorldState.is_maintenance_floor(floor_num):
		return
	if get_node_or_null("MaintenanceDoor") != null:
		return
	var d = MAINT_DOOR_SCENE.instantiate()
	d.name = "MaintenanceDoor"
	d.is_maintenance = true
	d.room_scene = "res://scenes/maintenance.tscn"
	d.apartment_id = "MAINT" + str(floor_num)
	d.global_position = Vector2(MAINT_DOOR_X, 364.0)   # apartment-door height
	add_child(d)


func _spawn_merchant(floor_num: int) -> void:
	if floor_num not in WorldState.MERCHANT_FLOORS:
		return
	# FLAMES ON THIS FLOOR keep the merchant behind the doors — they come out the moment
	# THIS floor's own fire is out (see _process). Only this floor's flames count: the
	# floor's DERIVED fire stage (`is_stair_fire`) stays lit for as long as the ORIGIN it
	# spread from burns, which can be another floor entirely — a merchant on 25 whose fire
	# the player put out refused to open because 24 still burned (owner, round 48k). A floor
	# that burned out (CHARRED) or was doused has nothing left to wait for. Call after
	# `_spawn_fire`: it reads the field that built.
	if floor_is_burning():
		_merchant_pending_fire = true
		return
	_do_spawn_merchant()


## True while a flame on THIS floor's own corridor is lit. The one question the merchant asks.
func floor_is_burning() -> bool:
	return _fire_field != null and is_instance_valid(_fire_field) and _fire_field.any_burning()


func _do_spawn_merchant() -> void:
	# The merchant scene renders its own elevator (interior + sliding doors),
	# so the hallway's static Elevator sprite is hidden on merchant floors.
	var static_elevator = get_node_or_null("Elevator")
	if static_elevator:
		static_elevator.visible = false
	var merchant = preload("res://scenes/merchant.tscn").instantiate()
	merchant.global_position = Vector2(1029.4999, 363.0)
	add_child(merchant)
	# Rode the lift onto the merchant's own floor — they reclaim their elevator and
	# grumble about it (docs/MAINTENANCE_ELEVATOR.md), then trade as normal.
	if WorldState.spawn_source == "elevator":
		HUD.show_dialogue("You rode MY lift? Cheeky. Fine — you're here now. Let's trade.", "", false, 4.5, MERCHANT_LIFT_AT)

func _spawn_world_drops(floor_num: int) -> void:
	var scene_path = scene_file_path   # THIS scene — a pan backdrop is not the current scene yet
	var drops = WorldState.get_world_drops_for_floor(floor_num, scene_path)
	if drops.is_empty():
		return
	var drop_scene = preload("res://scenes/world_drop.tscn")
	var is_maint := WorldState.is_maintenance_floor(floor_num)
	for drop_key in drops:
		var data = drops[drop_key]
		# A maintenance floor NEVER shows a wall extinguisher — the door owns that wall.
		# Block it at the render layer too, so a canister persisted in an old save (or added
		# by any path) can never appear here regardless of the data-layer cleanup.
		if is_maint and data["item_id"] == "036":
			continue
		var drop = drop_scene.instantiate()
		drop.item_id = data["item_id"]
		drop.amount = int(data.get("amount", 0))
		drop.instance_data = data.get("instance", {})
		drop.drop_key = drop_key
		drop.target_apartment = data.get("target_apartment", "")
		drop.global_position = Vector2(data["x"], data["y"])
		add_child(drop)

const CORRIDOR_FEET_Y := 419.0       # the corridor's floor line (docs/Y_PLANES.md)
const BODY_OFF_FLOOR := 12.0         # a body recorded further than this from it did not die standing on it


func _spawn_corpses(floor_num: int) -> void:
	var scene_path = scene_file_path   # THIS scene — a pan backdrop is not the current scene yet
	var corpse_positions = WorldState.get_corpse_positions_for_floor(floor_num, scene_path)
	if corpse_positions.is_empty():
		return
	# One way to lay a body, shared with the hallway, the lobby and the flats: it is the size of the thing that died (read off its own scene) and lies where it lay (corpse_sprite.gd —
	# a hard-coded x3 here once made every re-entered body three times as big as it fell).
	for entry in corpse_positions:
		var at: Vector2 = entry["pos"]
		# A corridor has one floor to lie on. (Saves from before round 59 hold bodies recorded part way up or down the stairs: one from up the flight is laid at the foot of it, one from down the shaft is out of sight.)
		var feet_y: float = at.y + CorpseSprite.feet(str(entry["type"]))
		if feet_y > CORRIDOR_FEET_Y + BODY_OFF_FLOOR:
			continue
		if feet_y < CORRIDOR_FEET_Y - BODY_OFF_FLOOR:
			at.y = CORRIDOR_FEET_Y - CorpseSprite.feet(str(entry["type"]))
		CorpseSprite.lay(self, str(entry["type"]), at)


## Where the ceiling is, and how far along it a thing may go either way: (y, from x, to x). enemy_zombie_rotten.gd runs along it. Between the two stairwells: nothing hangs over the steps.
func ceiling_span() -> Vector3:
	return Vector3(CEILING_Y, 235.0, 1115.0)
