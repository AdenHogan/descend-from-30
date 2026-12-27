extends Node2D

# --- Floor-30 tutorial: the 3004 barricade beat (first run only) -----------
# Tearing the 3004 barricade is LOUD; a zombie comes up the left stairs drawn
# by the noise, walks INTO the scene but holds at a distance, and only starts
# closing once the barricade is down — so the player clearly sees the choice:
# force the 3004 lock (1 club use, take the room) or kill the zombie (2 hits,
# the club breaks, the room is lost). See docs/TUTORIAL.md.
const HALL_ZOMBIE_SPAWN_X = 80.0
const HALL_ZOMBIE_HOLD_X = 260.0
const BARRICADE_HINT_RANGE = 90.0
const HALL_ZOMBIE_CASH = 25   # Bank Notes it drops if the player fights it
var hall_zombie: Node = null
var hall_choice_prompted: bool = false
var barricade_hint_shown: bool = false
var hall_force_break_done: bool = false


# Stair-pan support (same contract as building_floors): StairPan builds floor 30 as a
# PASSIVE backdrop above floor 29 when you climb back up, so it scrolls into view like
# any other floor, then promotes it in place with go_live(). Set BEFORE add_child().
var setup_floor: int = -1
var passive: bool = false
var _dormant: Array = []
const FLOOR_LIGHTING := preload("res://scripts/floor_lighting.gd")


func _ready() -> void:
	add_to_group("tutorial_guide")
	if WorldState.master_seed == 0:
		WorldState.new_game()
	if passive:
		# Drawn exactly as it will be once you arrive — corpses, drops, a fallen character,
		# lamps — but inert: no player, no triggers, no tutorial logic, no tint of its own
		# (one CanvasModulate per canvas; the live floor's grade covers the pan).
		PanBackdrop.drop_scene_player(self)
		_build_world()
		_dormant = PanBackdrop.make_inert(self)
		return
	var player = get_node("Player")
	WorldState.apply_time_tint(self, 30)   # top of the building — least infected
	if WorldState.spawn_source == "stair":
		# Y 386 = the shared corridor plane origin (feet on 419, level with every enemy).
		if WorldState.stair_spawn_side == "left":
			player.global_position = Vector2(148, 386.0)
		elif WorldState.stair_spawn_side == "right":
			player.global_position = Vector2(1202, 386.0)
			
	elif WorldState.spawn_source == "door" and WorldState.exit_spawn_x != 0.0:
		player.global_position.x = WorldState.exit_spawn_x
		player.global_position.y = 386.0
		load("res://scripts/building_floors.gd").close_door_behind(self, WorldState.exit_spawn_x)

	if WorldState.saved_player_x != 0.0:
		player.global_position = Vector2(WorldState.saved_player_x, WorldState.saved_player_y)
		WorldState.saved_player_x = 0.0
		WorldState.saved_player_y = 0.0

	# (The first-encounter zombie now lives INSIDE 3003 per the GDD — see
	# room.gd _spawn_tutorial_zombie — not out here in the corridor. The
	# corridor's own scripted zombie is the barricade beat below.)

	# Same framing as every corridor floor (the tilemap is exactly the shared band,
	# 243..435 — the old blue filler rows above/below are gone).
	_frame_camera(player)

	_build_world()
	# Journal memory: floor 30 is where every run begins — reveal it on the map.
	WorldState.note_floor_arrival(self, 30)

	# EVERY run's cold open (not just the first): black screen, banging, the new character's
	# first line, then the visible lockout at 3001. Plays once per run (opener_seen is reset by
	# new_game + advance_run, and saved, so Continue never replays it).
	if WorldState.current_floor == 30 and not WorldState.opener_seen:
		WorldState.opener_seen = true
		var intro = preload("res://scripts/intro_overlay.gd").new()
		var cfg := opener_config()
		for k in ["title_text", "time_word", "time_color", "name_text", "sub_text", "line_text", "cue"]:
			intro.set(k, cfg[k])
		add_child(intro)


# What this run's cold open says — ONE shape for all three runs (the owner's "synergy"): the
# game's title on its own screen (run 1 only), then the time-of-day card (the big coloured word +
# who this is + a subtitle) over the bloody handprint, then the CHARACTER'S OWN opening — their cue sound and
# first line (CharacterStory.opener: Joe's banging, Alex's scream, Vivianne's cat, Amina's empty stomach) — then,
# for the two who are locked out (Joe, Amina), the lockout lines at 3001; for the other two ("knock" false) one
# line as they set off. Lines: CharacterStory / TutorialManager.LINES. `cid` defaults to this run's character.
static func opener_config(cid: String = "") -> Dictionary:
	var run: int = WorldState.current_run
	var i: int = clampi(run - 1, 0, WorldState.RUN_NAMES.size() - 1)
	if cid == "":
		cid = WorldState.current_character()
	var op: Dictionary = CharacterStory.opener(cid)
	return {
		"title_text": "DESCEND FROM 30" if run <= 1 else "",
		"time_word": WorldState.RUN_NAMES[i].to_upper(),
		"time_color": Transition.TIME_WORD_COLORS[i],
		"name_text": WorldState.character_display_name(cid),
		"sub_text": WorldState.TIME_SUBTITLES[i],
		"line_text": str(op["line"]),
		"cue": str(op["cue"]),
		"knock": bool(op["knock"]),
		"lockout": CharacterStory.lockout_lines(cid, run),
		"walkout": str(op["walkout"]),
	}


func _build_world() -> void:
	# Everything that is part of the PLACE (not the arrival): the same whether the floor
	# loads fresh or is built as a pan backdrop, so nothing pops in when a pan commits.
	load("res://scripts/building_floors.gd").add_corridor_art(self,
		load("res://scripts/building_floors.gd").corridor_art_named("corridor_hallway", WorldState.current_run), ["left"])
	CorpseDepth.ensure(self)                          # the dead draw in front of whoever stands level with them (owner round 48h)
	load("res://scripts/building_floors.gd").add_endpoint_signs(self, 30, ["left"], true)
	load("res://scripts/stair_window.gd").attach(get_node_or_null("HallwayStaircaseLeft"), "down", false, 0, true, 30)   # the city behind its glass
	_add_floor_decals()
	_spawn_corpses(30)
	_spawn_world_drops(30)
	# A character who fell here (floor 30) leaves a recoverable body for the next one.
	WorldState.spawn_player_corpse_into(self, 30, scene_file_path, "")
	_spawn_backpack()
	_spawn_cat_cameo()
	# The wall sconces, like every other floor — otherwise the top floor sits dark at
	# night beside a lit floor 29 and the pan between them shows the seam.
	if get_node_or_null("FloorLighting") == null:
		var lights = FLOOR_LIGHTING.new()
		lights.name = "FloorLighting"
		add_child(lights)
		lights.setup(30, ["left"])   # only the down stairwell — floor 30 is the top
	# 3001 is a plain sprite, not a door — give it the same number plate the others carry (round 23)
	var d3001 = get_node_or_null("3001")
	if d3001 != null and d3001.get_node_or_null("Plate") == null:
		RoomDepth.add_leaf(d3001, Vector2(46, 84))                 # ...and the same depth: set back in its frame, the frame's shadow on the wall
		RoomDepth.add_door_cast(d3001, d3001.position - load("res://scripts/building_floors.gd").CORRIDOR_ART_POS, WorldState.current_run)
		var plate = load("res://scripts/door_plate.gd").new()
		d3001.add_child(plate)
		plate.setup("3001", "high")
	# Diegetic tutorial: blood-scrawled control hints are baked into the scene
	# (group "tutorial_blood") so they can be positioned/resized in the editor.
	# They only belong on the FIRST run — hide them otherwise.
	if not WorldState.is_first_run:
		for hint in get_tree().get_nodes_in_group("tutorial_blood"):
			if is_ancestor_of(hint):
				hint.visible = false


## Floor 30 dresses like every other floor (owner round 29: the decals are needed outside the tutorial, and
## the tutorial should look varied too despite being scripted): the same seeded dressing + wall marks. The
## FIRST run keeps clear of its blood-text hints (their blocks are reserved) and shows a little more horror.
func _add_floor_decals() -> void:
	var CD = load("res://scripts/corridor_decals.gd")
	var BF = load("res://scripts/building_floors.gd")
	var origin: Vector2 = BF.CORRIDOR_ART_POS
	var keep: Array = [Rect2(884, 60, 72, 100)]                      # the lift (local): nothing stands in front of it
	if WorldState.is_first_run:
		for hint in get_tree().get_nodes_in_group("tutorial_blood"):
			if is_ancestor_of(hint) and hint.has_method("block_size"):
				var sz: Vector2 = hint.block_size()
				keep.append(Rect2(hint.position.x - sz.x * 0.5 - origin.x - 4.0, hint.position.y - origin.y - 4.0, sz.x + 8.0, sz.y + 22.0))
	CD.add_to(self, 30, WorldState.current_run, "corridor_hallway", origin, keep, 0.16 if WorldState.is_first_run else 0.0)


# Where the backpack lies: on the floor just to the right of 3001's door (x 829 ± 23), where every run
# starts. The FIRST run's lies in 3003 instead (the tutorial teaches the inventory there).
const BACKPACK_X := 884.0
const BACKPACK_FEET_Y := 419.0


func _spawn_backpack() -> void:
	# Packless rule: a new character has only pockets until they take this. Not laid out once they have
	# one, nor on the tutorial run (3003's), and never twice (the pan backdrop + the live floor share it).
	if not WorldState.packless_rule or WorldState.has_backpack or WorldState.is_first_run:
		return
	if get_node_or_null("BackpackPickup") != null:
		return
	var pack = load("res://scripts/backpack_pickup.gd").new()
	pack.name = "BackpackPickup"
	add_child(pack)
	pack.global_position = Vector2(BACKPACK_X, BACKPACK_FEET_Y)


## Vivianne's cat on floor 30 (round 37): sitting in the hall at the start of her run; when she nears it bolts for the stairwell and is gone —
## the hook that sends her down. Live-only, once (the pan backdrop and any re-entry skip it once she has seen it or it has gone).
const CAT_CAMEO_X := 600.0
const CAT_CAMEO_BOLT_X := 190.0


func _spawn_cat_cameo() -> void:
	if passive or not WorldState.story_rule or WorldState.current_character() != CharacterStory.VIVIANNE or WorldState.current_run < 1:
		return
	if CharacterStory.flag("cat_seen") or get_node_or_null("Cat") != null or not preload("res://scripts/cat_actor.gd").art_present():
		return
	var cat = preload("res://scripts/cat_actor.gd").new()
	cat.name = "Cat"
	cat.position = Vector2(CAT_CAMEO_X, 419.0)
	cat.bolt_to_x = CAT_CAMEO_BOLT_X
	add_child(cat)


func _frame_camera(player: Node) -> void:
	PanBackdrop.frame_camera(self, player)


# Wake the passive backdrop into the live floor 30, in place (StairPan._adopt reparents the
# live player in first). No intro, no announce: you walked up here, you didn't load in.
func go_live() -> void:
	if not passive:
		return
	passive = false
	PanBackdrop.restore(_dormant)
	PanBackdrop.wake_scenery(self)
	WorldState.apply_time_tint(self, 30)
	WorldState.note_floor_arrival(self, 30)

func _process(delta: float) -> void:
	if passive:
		return
	if not (WorldState.is_first_run and WorldState.current_floor == 30):
		return
	_track_first_steps(delta)
	_maybe_hint_barricade()
	_maybe_break_club_on_force()
	if WorldState.killed_zombies.has(TutorialManager.HALLWAY_ZOMBIE_KEY):
		return
	var d3004 = WorldState.get_door_state("3004")
	var barricade_up = d3004 == WorldState.DoorState.BARRICADED_LOCKED \
			or d3004 == WorldState.DoorState.BARRICADED_FORCEABLE
	# The noise of barricade work summons it (once any progress is banked);
	# if the barricade is already down (re-entry), it's simply here.
	if hall_zombie == null:
		if WorldState.barricade_progress.get("3004", 0.0) > 0.05 or not barricade_up:
			_spawn_hall_zombie()
		return
	if not is_instance_valid(hall_zombie) or hall_zombie.is_dead:
		return
	# The barricade just came down: the corridor zombie is loose. No forced
	# kill-vs-3004 pause any more (the descent choice at the stairs is the real
	# decision) — just say the line and release it as an emergent threat.
	if not barricade_up and hall_zombie.tutorial_frozen and not hall_choice_prompted:
		hall_choice_prompted = true
		TutorialManager.say(TutorialManager.LINES["hall_choice"])
		_release_hall_zombie()


## The first run: how far they have walked since control was theirs (the WALK card is done after a few steps), and how long the "it's up to you" card has been up.
const FIRST_STEPS := 46.0
const FREE_CARD_TIME := 14.0
var _first_x := INF
var _walked := false
var _free_left := FREE_CARD_TIME

func _track_first_steps(delta: float) -> void:
	var pl = get_node_or_null("Player")
	if pl == null or pl.is_cutscene or Transition.busy:
		return
	if _first_x == INF:
		_first_x = pl.global_position.x
	elif absf(pl.global_position.x - _first_x) > FIRST_STEPS:
		_walked = true
	if HUD.tutorial_card != null and HUD.tutorial_card.shown_id == "free":
		_free_left -= delta


## What the first run's instruction card should say out here (TutorialManager.current_task; ids are TutorialCard.TASKS). Worked out from what is true now.
func tutorial_task(player: Node2D) -> Dictionary:
	if hall_zombie != null and is_instance_valid(hall_zombie) and not hall_zombie.is_dead and not hall_zombie.tutorial_frozen:
		return {"id": "to_combat"} if WorldState.is_scavenge_mode and not player.is_switching_mode else {"id": "hall_fight", "at": hall_zombie.global_position + Vector2(0, -46)}
	var over := Vector2(0, -14)                # on the door's upper half: under its number pill and the writing over it
	var d3003 = get_node_or_null("3003")
	var d3002 = get_node_or_null("3002")
	if d3003 == null or d3002 == null:
		return {}
	if not WorldState.killed_zombies.has(TutorialManager.TUTORIAL_ZOMBIE_KEY):
		if not _walked and WorldState.spawn_source != "door":
			return {"id": "move", "at": d3003.global_position + over}
		return {"id": "enter_3003" if d3003.player_nearby else "goto_3003", "at": d3003.global_position + over}
	if WorldState.get_door_state("3002") != WorldState.DoorState.OPEN:
		if d3002._find_key_for_apartment() < 0:
			return {"id": "get_key", "at": d3003.global_position + over}
		if not d3002.player_nearby:
			return {"id": "goto_3002", "at": d3002.global_position + over}
		return {"id": "use_key" if WorldState.is_scavenge_mode or player.is_switching_mode else "door_scavenge", "at": d3002.global_position + over}
	if not TutorialManager.has_said("3002_entry"):
		return {"id": "enter_3002" if d3002.player_nearby else "goto_3002", "at": d3002.global_position + over}
	return {"id": "free", "at": Vector2(171, 300)} if _free_left > 0.0 else {}


func start_opener_lockout() -> void:
	# Called by intro_overlay after the title fades. A character who is LOCKED OUT of their flat (Joe, Amina — opener "knock")
	# steps up and bangs on their own door 3001, gets no answer, and says their lockout lines (the up-to-the-door movement is
	# knock_door; the lines chain on any key / click); the others (Alex, Vivianne) just say their one line and set off. Either way
	# the run's personal quest begins when the opening ends (CharacterStory.begin_run_quest — the banner).
	TutorialManager.begin()
	var player = get_tree().get_first_node_in_group("player")
	var door = get_node_or_null("3001")
	if player == null:
		return
	if not bool(opener_config()["knock"]):
		_opener_walkout()
		return
	if door != null and player.has_method("knock_door"):
		player.knock_door(door.global_position, _opener_lockout_lines)
	else:
		_opener_lockout_lines()


var _lockout_queue: Array = []


func _opener_lockout_lines() -> void:
	_lockout_queue = opener_config()["lockout"].duplicate()
	_next_lockout_line()


func _next_lockout_line() -> void:
	if _lockout_queue.is_empty():
		CharacterStory.begin_run_quest()
		return
	TutorialManager.prompt(str(_lockout_queue.pop_front()), "interact", _next_lockout_line)


## The two who aren't locked out: one spoken line (no pause) as they set off, then the quest banner.
func _opener_walkout() -> void:
	var line: String = str(opener_config()["walkout"])
	if line != "":
		TutorialManager.say(line)
	CharacterStory.begin_run_quest()


func _maybe_hint_barricade() -> void:
	# After 3003 is cleared, the first time the player walks past the still-
	# barricaded 3004, pause and flag that it can be torn down — faster with a
	# weapon (foreshadows both the removal AND that it'll cost durability).
	if barricade_hint_shown:
		return
	if not WorldState.killed_zombies.has(TutorialManager.TUTORIAL_ZOMBIE_KEY):
		return  # 3003 not cleared yet
	var d3004 = WorldState.get_door_state("3004")
	if not (d3004 == WorldState.DoorState.BARRICADED_LOCKED
			or d3004 == WorldState.DoorState.BARRICADED_FORCEABLE):
		return
	var player = get_tree().get_first_node_in_group("player")
	var door = get_node_or_null("3004")
	if player == null or door == null:
		return
	if absf(player.global_position.x - door.global_position.x) > BARRICADE_HINT_RANGE:
		return
	barricade_hint_shown = true
	TutorialManager.prompt(
		TutorialManager.LINES["3004_hint"],
		"interact", _on_barricade_hint)


func _on_barricade_hint() -> void:
	pass


func _maybe_break_club_on_force() -> void:
	# The force-vs-fight choice must leave the player weaponless either way:
	# fighting breaks the club on the 2nd hit; forcing 3004's lock would leave
	# a sliver of durability, so we snap it here — the scripted "one job left"
	# payoff — the moment 3004 opens. (They pick up the 3005 Hammer next.)
	if hall_force_break_done:
		return
	if not WorldState.killed_zombies.has(TutorialManager.TUTORIAL_ZOMBIE_KEY):
		return  # barricade beat not reached yet
	if WorldState.get_door_state("3004") != WorldState.DoorState.OPEN:
		return
	hall_force_break_done = true
	var broke = false
	for i in range(WorldState.inventory.size()):
		var inst = WorldState.inventory[i]
		if inst.item_id == "012" and not inst.is_depleted:
			inst.current_durability = 0
			inst.is_depleted = true
			if HUD.selected_slot == i:
				HUD.selected_slot = -1
			broke = true
	HUD.refresh_inventory()
	if broke:
		TutorialManager.prompt(TutorialManager.LINES["hall_force_break"],
			"interact", _on_force_break)


func _on_force_break() -> void:
	pass


func _release_hall_zombie() -> void:
	if hall_zombie != null and is_instance_valid(hall_zombie):
		hall_zombie.tutorial_shamble = true
		hall_zombie.tutorial_release()


func _spawn_hall_zombie() -> void:
	var zombie = preload("res://scenes/enemy_zombie_standard.tscn").instantiate()
	zombie.global_position = Vector2(HALL_ZOMBIE_SPAWN_X, 370.0)   # feet on 419 from frame 0 (standard rig)
	zombie.spawn_key = TutorialManager.HALLWAY_ZOMBIE_KEY
	zombie.tutorial_scripted = true   # deterministic 2-hit kill, no RNG
	zombie.tutorial_frozen = true
	zombie.tutorial_hold_x = HALL_ZOMBIE_HOLD_X
	zombie.tutorial_cash_drop = HALL_ZOMBIE_CASH  # fighting it still pays out
	if WorldState.zombie_positions.has(TutorialManager.HALLWAY_ZOMBIE_KEY):
		var saved = WorldState.zombie_positions[TutorialManager.HALLWAY_ZOMBIE_KEY]
		zombie.global_position = Vector2(saved["x"], saved["y"])
	add_child(zombie)
	hall_zombie = zombie
	TutorialManager.say_once("hall_zombie", TutorialManager.LINES["hall_zombie"])


func _spawn_corpses(floor_num: int) -> void:
	var scene_path = scene_file_path   # THIS scene — a pan backdrop is not the current scene yet
	var corpse_positions = WorldState.get_corpse_positions_for_floor(floor_num, scene_path)
	if corpse_positions.is_empty():
		return
	# One way to lay a body, shared with the corridors, the lobby and the flats: it is the size of the thing that died (read off its own scene) and lies where it lay (corpse_sprite.gd).
	for entry in corpse_positions:
		CorpseSprite.lay(self, str(entry["type"]), entry["pos"])

func _spawn_world_drops(floor_num: int) -> void:
	var scene_path = scene_file_path   # THIS scene — a pan backdrop is not the current scene yet
	var drops = WorldState.get_world_drops_for_floor(floor_num, scene_path)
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
