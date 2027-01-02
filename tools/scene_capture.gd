extends Node

# DEV TOOL — plays a scripted sequence against the REAL game and saves rendered frames, so a
# flow (the cold open, the tutorial, a death → next run) can be reviewed without a playtest.
# Needs a rendering driver (not --headless):
#
#   xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 \
#       res://tools/scene_capture.tscn -- --out=/tmp/cap --tutorial=1 \
#       --steps="newgame,w:60,s,k:SPACE,rec:90:6,x:560,a:interact,rec:120:10"
#
# Steps (comma separated):
#   newgame          Game.new_game() — exactly what the title screen's New Game does
#   scene:<path>     change to a scene (res://...)
#   w:<n>            wait n frames
#   s                one screenshot
#   rec:<n>:<every>  wait n frames, screenshot every <every> frames
#   k:<KEY>          tap a physical key (SPACE, E, W, ESCAPE, Q ...)
#   a:<action>       tap an input action (interact, attack, push, move_up ...)
#   hold:<action>:<n> hold an action for n frames (screenshots every 10)
#   x:<px>           teleport the player to x (keeping its current floor line)
#   chaser:<dx>[:clear][:<kind>]  an enemy <dx> px from the player (negative = left; a standard unless a kind is named: crawler, big, longarm, spitter, flyer), already chasing it (look at a chase / the stairs it follows through); `clear` sends every other enemy away first
#   clear[:<group>]  send every enemy of the scene away (except the members of that group, e.g. `clear:bulb`): a floor's own dead crowding a look at one creature
#   near:<anchor>    stand the player beside that scavenge node (in reach of it)
#   go:<px>          walk the player to x (click-to-move target) and wait until arrived
#   floor:<n> run:<n> set WorldState.current_floor / current_run
#   arrived:<n>      tell the world the player has just reached floor n (what a stair or a lift does: the maintenance worker's leash reads it)
#   give:<id>[:<lvl>] put an item in the inventory (optionally at a workbench level)
#   sel:<n>          select an inventory slot (what the attack key uses)
#   pack:<k|-1|x>    open the backpack ring (kneel first — add a w: step) with the pointer on item k (-1 = middle, x = close)
#   ringmenu:<k>     open the open pack ring's right-click menu on item k;  ringdrag:<k>[:out]  start dragging item k (pointer stays where pack:<j> put it; `out` lets go off the ring)
#   tip:<n>          hover the pointer over inventory slot n (shows its tooltip after a beat)
#   scrap:<n>        set the scrap counter
#   valour:<n>       set the profile's Descent Valour
#   perk:<id>        record a perk as acquired this session (the Valour offer's pool)
#   chron:<run>:<deepest>:<dead|survived>  set a run's deepest floor + outcome (for scoring)
#   perm:<id>        keep a perk permanently (the profile's collection)
#   finish           score the session (WorldState.finish_session) → Valour + offer
#   mapdemo          fill the journal map's memory with a plausible descent (floors 30-14 seen, doors, fire, the dead, a body) — for reviewing it
#   hud:<method>     call a no-arg HUD method (e.g. refresh_inventory)
#   journal:<0-3|x>[:<spot>]  open the journal on a tab (3 = Codex) / close it; with a spot, pointing at it (journal:2:21:2103, journal:2:21:floor)
#   shop:<offer|wares|take|buy:<i>|x>  open the merchant's page on the floor's offer / the wares (after a `notes:` step) / close it       notes:<n>  set the wallet to n notes
#   bench:<upgrade|repair|salvage|x>  open the workbench on a tab (give a weapon first: give:001)
#   loot:<apartment>:<anchor>:<item id>[:<search fraction>]  open the found-item panel on a node (with a fraction: mid-search at that point; without: the finished result); loot:x closes it
#   <square|rounded|circle>  shape of the in-hand box;  wear:<0..1>  wear the selected item to that fraction
#   kill             kill the player now (player._die → the real Game.game_over flow)
#   hit:<group>[:<amount>[:<type>]]  damage the first live member of a group as a swing would (default 99, "bludgeon") - to look at a death (the Bloated's burst and the halves that come out of it)
#   tell:<group>:<alert|search|fear>[:<seconds>]  hang a tell mark (! ? …) over the first live member of a group that carries one - to look at where it sits against the head it belongs to
#   touch:<on|off>   force the phone's on-screen controls on / off (docs/CONTROLS.md)
#   hp:<n>           set health
#   joeclips:<on|off>  Joe's Pixel Lab clips (the vault's, the balcony jump's, the stairs'): off = what he had before them - for a "before" take of a pan that now plays them (the game's default is on)
#   balcony:<apartment>:<slot>[:rope]  the player steps out onto that balcony of the flat he is in (the real `enter_balcony_plane`, the floor below built behind him) and commits to the drop: a jump, or with `rope` the rope's descent (round 54a); `rec` after it
#   ws:<prop>:<val>  set any WorldState field (e.g. ws:current_apartment_id:2003, ws:dev_hazard_mode:3)
#   prop:<group>:<node path>:<prop>:<val>  set a property on a node under the group's first member ("." = the member itself): take ONE part away and measure the rest (prop:flyer:AnimatedSprite2D:visible:0)
#   setting:<prop>:<val>  set a SettingsManager field in memory, never saved (e.g. setting:reduce_flashing:1 - the calmer Seam and fuse box); an unknown name is a warning, not a silent pass
#   borderwatch:<right|left>:<edge_x|down|up>  A REAL-RENDERER check of a stairwell's HARD BORDER (docs/Y_PLANES.md, round 53n): from this step on, EVERY frame drawn while a stair pan runs is read back and every pixel painted in the player's KEY
#                     COLOUR (the step tints him over-bright magenta: red and blue only, so a lit sprite pixel has g 0 and r, b high - the scene's near-blacks have no blue) is mapped back to WORLD x through the canvas transform; a key pixel on the far side of <edge_x> (right: world x above it,
#                     left: below it) is a LEAK (`down` / `up` = StairPan's own post edge for that crossing). The run prints `borderwatch: ...` at the end and exits 1 on a leak, or when it never saw the figure at all (a check that cannot see him cannot pass). Needs a rendering driver.
#   drop:<slot>      discard an inventory slot to the floor (what the pack ring's Drop does)
#   search:<apt>:<anchor>  mark a node searched → its drawer / door opens (open_furniture.gd)
#   breach:<apt>     make that flat's door BREACHED (before its room loads)
#   anchor:<apt>:<anchor>:<item>  put an item in a node BEFORE its room loads (so the node is live and drawn)
#   cast:<joe|vivianne|alex|amina>  draw the player as that character, whoever's run it is (the look only);  lineup[:<animation>[:<gap>]]  the four of them side by side from the player to the right, playing that strip
#   people[:<x0>:<x1>[:<size>[:<neighbours|players|dead>]]]  spawn the look-test neighbours (assets/people) walking about on the player's feet line
#   anchors          print the scavenge nodes of the current scene (name + screen position)
#   npc:<role>:<weapon|->:<look>:<dx>[:<pose>]  a real survivor (scripts/survivor.gd: defender / hider / waiter / host / patient) <dx> px from the player (@<x> = at that world x); with a pose name it only stands in that pose
#                    (its thinking off) - to look at the neighbours' art (NeighbourRig, tools/art/neighbours.py) in the real light.  resident:<temper>:<weapon|->:<look>:<dx>  one of the people behind doors (then talkto[:<answer>+<answer>])
#   flats:<room>     print the current floor's flats that hold that room type;  spots  print the scene's hiding places;  hidein:<piece|way>  hide the player in the first one of that kind
#   torch:<on|off>   (a torch is given if the pack has none) switch the player's torch on / off - its beam, in the real scene (spawn a Seam AFTER `lightsout`: that step puts out every light that is not the player's, a Seam's too)
#   lightsout        put out every light of the scene but the player's own;  face:<left|right>  turn the player;  use:<slot>  use an inventory slot (the torch: on / off)
#   eval:<method>    call a no-arg method on the current scene
#   call:<group>:<method>[:<arg>]  call a method on the first node in a group (e.g. modal_panel)
# Other args: --tutorial=1|0 (first-run tutorial on/off), --seed=<n>.

const RingGeo := preload("res://scripts/ring_geo.gd")
const ModuleGeo := preload("res://scripts/module_geo.gd")
const BalconyGeo := preload("res://scripts/balcony_geo.gd")
var _out := "/tmp/cap"
var _steps: PackedStringArray = []
var _tutorial := true
var _seed := 0
var _n := 0
var _shop = null
var _bench = null


# borderwatch (see the header): the side of the wall the figure may NOT be seen on, and what the watch measured
const BW_KEY_TINT := Color(8.0, 0.0, 8.0, 1.0)   # over-bright magenta: a lit sprite pixel stays far above the scene's own near-black reds (they have no blue)
const BW_WALL_H := 173.0     # the rows a stairwell's wall holds: its art's 144 from the opening top, then the corridor floor band to its bottom edge (435 - 262; docs/Y_PLANES.md)
var _bw_side := ""
var _bw_edge := 0.0
var _bw_y0 := -1.0e9          # the rows of the wall the border belongs to (world y): a figure on the OTHER floor of the pan frame is not behind this wall
var _bw_y1 := 1.0e9
var _bw_frames := 0          # frames drawn while the pan ran
var _bw_seen := 0            # key pixels on the ALLOWED side (the detector sees the figure)
var _bw_seen_frames := 0     # pan frames with at least one key pixel anywhere
var _bw_leaks := 0           # key pixels beyond the edge, summed over frames
var _bw_leak_frames := 0
var _bw_far := 0.0           # the furthest world x beyond the edge a key pixel was seen at
var _bw_worst := -1          # the pan-frame number of the worst leak (its PNG is saved)
var _bw_worst_n := 0
var _bw_size_note := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS    # the tutorial pauses the tree; keep driving it
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--steps="):
			_steps = a.substr(8).split(",", false)
		elif a.begins_with("--tutorial="):
			_tutorial = a.substr(11) == "1"
		elif a.begins_with("--seed="):
			_seed = int(a.substr(7))
	DirAccess.make_dir_recursive_absolute(_out)
	# Hand "current scene" to a stub so scene changes don't free this driver.
	var stub := Node.new()
	get_tree().root.add_child.call_deferred(stub)
	await get_tree().process_frame
	get_tree().current_scene = stub
	WorldState.set_tutorial_completed(not _tutorial)
	for step in _steps:
		await _do(step.strip_edges())
	print("scene_capture: %d frames -> %s" % [_n, _out])
	get_tree().quit(_borderwatch_report())


func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _do(step: String) -> void:
	var p := step.split(":")
	match p[0]:
		"newgame":
			# The seed has to be in place BEFORE the new game rolls one (Game.new_game fades first,
			# then starts — setting master_seed after it was always overwritten).
			WorldState.dev_seed = _seed
			await Game.new_game()
			WorldState.dev_seed = 0
			await _frames(2)
		"scene":
			get_tree().change_scene_to_file(p[1] + ":" + p[2] if p.size() > 2 else p[1])
			await _frames(2)
		"w":
			await _frames(int(p[1]))
		"s":
			await _shot()
		"rec":
			var every: int = int(p[2]) if p.size() > 2 else 6
			for i in int(p[1]):
				if i % every == 0:
					await _shot()
				else:
					await _frames(1)
		"k":
			await _key(p[1])
		"joewalk":
			# joewalk:se2 / se / e / off — which of Joe's Pixel Lab walks the player plays (PlayerRig.joe_walk; off = the project's template walk; the game's default is se2)
			PlayerRig.joe_walk = "" if p.size() < 2 or p[1] == "off" else p[1]
			var jw = _player()
			if jw != null:
				HandDrawnOverlay.set_gait(jw, PlayerRig.joe_walk, PlayerRig.joe_run)
			await _frames(2)
		"joerun":
			# joerun:se / off — which of Joe's Pixel Lab runs the player plays (PlayerRig.joe_run; off = the project's template run; the game's default is se)
			PlayerRig.joe_run = "" if p.size() < 2 or p[1] == "off" else p[1]
			var jr = _player()
			if jr != null:
				HandDrawnOverlay.set_gait(jr, PlayerRig.joe_walk, PlayerRig.joe_run)
			await _frames(2)
		"joeclips":
			# joeclips:on / off - Joe's Pixel Lab clips (PlayerRig.joe_clips; off = what he had before them, for a "before" take of a pan that now plays them; the game's default is on)
			PlayerRig.joe_clips = p.size() < 2 or p[1] != "off"
			var jc = _player()
			if jc != null:
				HandDrawnOverlay.set_gait(jc, PlayerRig.joe_walk, PlayerRig.joe_run)
			await _frames(2)
		"balcony":
			# balcony:<apartment>:<slot>[:rope] - step out onto that balcony of the flat the player is in (the real `enter_balcony_plane`, the floor below built behind him) and commit to the drop: a jump, or with `rope` the rope's descent
			var pb = _player()
			if pb != null and p.size() > 2:
				var slot_b: int = int(p[2])
				var bx: float = float(ModuleGeo.LEFT_WALL_X + slot_b * ModuleGeo.WIDTH) + BalconyGeo.CENTER_DX
				pb.global_position.x = bx
				await _frames(2)
				await pb.enter_balcony_plane(bx, WorldState.balcony_below(p[1]), slot_b)
				await _frames(6)
				pb._do_balcony_descent(p[1], slot_b, p.size() < 4 or p[3] != "rope")
			await _frames(1)
		"walkrec":
			# walkrec:<action>[+<action>...]:<frames>[:<every>] — hold one or more actions (`move_right+sprint` is a run) while recording every <every>th frame (`rec` only watches; `hold` keeps a shot every 10th frame)
			var acts: PackedStringArray = p[1].split("+")
			for act in acts:
				var down := InputEventAction.new()
				down.action = act
				down.pressed = true
				Input.parse_input_event(down)
			var every_w: int = int(p[3]) if p.size() > 3 else 2
			for i in int(p[2]):
				if i % every_w == 0:
					await _shot()
				else:
					await _frames(1)
			for act in acts:
				var up_w := InputEventAction.new()
				up_w.action = act
				up_w.pressed = false
				Input.parse_input_event(up_w)
			await _frames(2)
		"a":
			await _action(p[1], 1)
		"hold":
			await _action(p[1], int(p[2]))
		"x":
			var pl = _player()
			if pl != null:
				pl.global_position.x = float(p[1])     # keep the scene's own floor line (rooms ≠ corridor)
			await _frames(1)
		"chaser":
			# chaser:<dx>[:clear] — a standard enemy <dx> px from the player (negative = to its left), already on its heels: for looking at a chase and at the stairs it follows you through.
			# `clear` first sends every other enemy of the scene away (so nothing else crowds the picture or holds a stairwell shut)
			var pl = _player()
			var scn = get_tree().current_scene
			var kind := "standard"                  # chaser:<dx>[:clear][:<kind>] — any of standard / crawler / big / longarm / spitter / bulb / flyer (their spawn origins as building_floors places them)
			for extra in p.slice(2):
				if extra == "clear":
					for other in get_tree().get_nodes_in_group("zombie"):
						other.queue_free()
					await _frames(2)
				elif ["standard", "crawler", "big", "longarm", "spitter", "bulb", "flyer", "overgrown", "rotten", "crawler_rotten"].has(extra):
					kind = extra
			if pl != null and scn != null:
				var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
				z.spawn_key = "capture:chaser"
				scn.add_child(z)
				z.global_position = Vector2(pl.global_position.x + float(p[1]), 370.0 if kind in ["standard", "overgrown", "rotten"] else 374.0)
				z.alert_timer = 99999.0
				z.state = "chase"
			await _frames(2)
		"clear":
			var keep: String = p[1] if p.size() > 1 else ""
			for other in get_tree().get_nodes_in_group("zombie"):
				if is_instance_valid(other) and (keep == "" or not other.is_in_group(keep)):
					other.queue_free()
			await _frames(2)
		"near":
			# near:<anchor name> — stand the player beside that scavenge node (in reach, the scene's own floor line)
			var pl = _player()
			if pl != null:
				for cand in get_tree().get_nodes_in_group("scavenge_anchor"):
					if str(cand.name) == p[1] and cand is Node2D:
						pl.global_position.x = (cand as Node2D).global_position.x - 8.0
			await _frames(3)
		"go":
			var pl = _player()
			if pl != null and pl.has_method("set_move_target"):
				pl.set_move_target(float(p[1]))
				var guard := 0
				while is_instance_valid(pl) and absf(pl.global_position.x - float(p[1])) > 6.0 and guard < 900:
					if guard % 15 == 0:
						await _shot()
					else:
						await _frames(1)
					guard += 1
		"give":
			# give:<item id>[:<workbench level>]
			var inst := ItemInstance.new()
			inst.setup(p[1])
			if p.size() > 2:
				inst.level = int(p[2])
			WorldState.inventory.append(inst)
			WorldState.note_item_seen(p[1])
			HUD.refresh_inventory()
		"perk":                                      # perk:<id>  an upgrade already taken at the merchant
			WorldState.active_upgrades.append(p[1])
		"sel":
			HUD.select_slot(int(p[1]))
		"pack":
			# pack:<k> opens the backpack ring with the pointer on item k (pack:-1 = the middle); pack:x closes it.
			var w = HUD.pack_wheel
			var pl = get_tree().get_first_node_in_group("player")
			if p[1] == "x":
				if pl != null:
					pl.end_pack(false)
			else:
				if not w.is_open:
					var ok: bool = w.toggle()
					if not ok:    # say WHY the pack refused (no backpack / not in play / busy / the wheel's own reason), so a capture never silently shows nothing
						print("scene_capture: pack refused: player=%s %s | wheel: %s | has_backpack=%s" % [str(pl), str(pl.pack_blocked_reason()) if pl != null else "-", str(w.blocked_reason()), str(WorldState.has_backpack)])
					for _i in 30:
						await get_tree().process_frame
				var k := int(p[1])
				w.mouse_override = w.centre if k < 0 else RingGeo.slot_position(w.centre, k, w.slots.size(), w.RING_R)
		"packrec":
			# packrec:<open frames>:<stand frames>[:<every>] — open the backpack and RECORD while the player kneels and the pack opens (`pack:` only waits, unrecorded), then stand them up and record that too (needs `haspack`)
			var wr = HUD.pack_wheel
			var plr = get_tree().get_first_node_in_group("player")
			var every_pk: int = int(p[3]) if p.size() > 3 else 2
			if not wr.is_open and not wr.toggle():
				print("scene_capture: packrec refused: %s | wheel: %s | has_backpack=%s" % [str(plr.pack_blocked_reason()) if plr != null else "-", str(wr.blocked_reason()), str(WorldState.has_backpack)])
			for i in int(p[1]):
				if i % every_pk == 0:
					await _shot()
				else:
					await _frames(1)
			if plr != null:
				plr.end_pack(false)
			for i in int(p[2]):
				if i % every_pk == 0:
					await _shot()
				else:
					await _frames(1)
		"anchors":
			# anchors — print the scene's search nodes (name, x) so a capture can say `near:<name>`
			for cand in get_tree().get_nodes_in_group("scavenge_anchor"):
				if cand is Node2D:
					print("anchor: %s at x=%.0f (%s)" % [str(cand.name), (cand as Node2D).global_position.x, str(cand.get_class())])
			await _frames(1)
		"ringmenu":
			# ringmenu:<k> opens the open ring's right-click menu on item k;  ringdrag:<k>[:<out>] starts dragging item k (pointer where pack:<j> put it, or `out` = let go off the ring)
			var rw = HUD.pack_wheel
			if p[0] == "ringmenu":
				rw.open_menu(int(p[1]))
			await _frames(2)
		"ringdrag":
			var rw2 = HUD.pack_wheel
			rw2.drag_k = int(p[1])
			if p.size() > 2 and p[2] == "out":
				rw2.mouse_override = rw2.centre + Vector2(rw2.RING_R + 190.0, 40.0)
			await _frames(2)
		"tip":
			HUD.set_hotbar_visible(true)
			HUD.tip_mouse_override = HUD.slots[int(p[1])].get_global_rect().get_center()
		"mapdemo":
			for f in range(30, 13, -1):
				WorldState.visited_floors[str(f)] = true
			for f in [29, 27, 24, 22, 20, 18]:
				WorldState.floors_enemy_seen[str(f)] = true
			WorldState.map_sights["29"] = {"dead": [336.0, 904.0], "people": [], "run": 1}
			WorldState.map_sights["22"] = {"dead": [288.0, 440.0, 816.0], "people": [624.0], "run": 1}
			WorldState.map_sights["18"] = {"dead": [560.0], "people": [], "run": 1}
			for id in ["2901", "2903", "2203", "2005", "1802"]:
				WorldState.map_entered[id] = true
			WorldState.note_flat("2203", ["a", "b", "c"], 1)
			WorldState.note_flat("1802", [], 0)
			WorldState.mark_anchor_searched("2203", "x")
			WorldState.set_anchor_item("2203", "x", "006")
			WorldState.mark_anchor_searched("2203", "y")
			WorldState.set_anchor_item("2203", "y", "014")
			WorldState.note_heard("2105", {"category": "few"})
			WorldState.note_heard("below:13", {"category": "many"})
			WorldState.door_states["2504"] = WorldState.DoorState.BREACHED
			WorldState.door_states["2302"] = WorldState.DoorState.BARRICADED_FORCEABLE
			WorldState.door_states["1703"] = WorldState.DoorState.BREACHED
			var cells: Array = []
			for i in 26:
				cells.append(1 if i in [9, 10, 11, 12] else (2 if i in [7, 8, 13] else 0))
			WorldState.fire_cells[str(20) + ":" + str(WorldState.current_run)] = {"stage": 1, "cells": cells}
			WorldState.player_corpses["1"] = {"floor": 17, "scene": "res://scenes/building_floors.tscn", "apartment_id": "", "x": 700.0, "y": 419.0, "feet": true, "notes": 0, "scrap": 0, "items": []}
		"bodies":
			# bodies — print every fallen player's body in the scene (where, whose, which picture, where it was drawn)
			for b in get_tree().get_nodes_in_group("player_corpse"):
				print("body: at %s character=%s face_left=%s picture=%s drawn_rect=%s visible=%s z=%d" % [str(b.global_position), str(b.get("character")), str(b.get("face_left")), str(b.get("_body_tex") != null), str(b.get("drawn_rect")), str(b.visible), b.z_index])
			await _frames(1)
		"corpse":
			# corpse:<floor>:<x>[:left|right[:<item>+<item>…]] — a fallen body of run 1's character (Joe's: run 1 is always him) lying on that corridor floor at x, facing left when `left` is given; set it BEFORE the scene loads (needs `run:2` or more)
			WorldState.player_corpses["1"] = {"floor": int(p[1]), "scene": "res://scenes/building_floors.tscn", "apartment_id": "", "x": float(p[2]), "y": 419.0, "feet": true, "left": p.size() > 3 and p[3] == "left", "notes": 5, "scrap": 0, "items": []}
			if p.size() > 4:
				for id in p[4].split("+"):
					WorldState.player_corpses["1"]["items"].append({"item_id": id, "current_durability": 9, "count": 1})
			await _frames(1)
		"bodytake":
			# bodytake:<index> — take that thing off run 1's body, as its ring does
			WorldState.take_body_item("1", int(p[1]))
			await _frames(3)
		"ajar":
			# ajar:<flat id> — the player left that flat's door open the last time they came out of it (WorldState.doors_ajar); set it BEFORE the corridor loads and its door is drawn ajar (round 53j)
			WorldState.doors_ajar[p[1]] = true
		"valour":
			WorldState.valour = int(p[1])
		"perk":
			WorldState.note_perk_acquired(p[1])
		"chron":
			WorldState.run_chronicle[int(p[1]) - 1]["deepest_floor"] = int(p[2])
			WorldState.set_run_outcome(int(p[1]), p[3])
		"perm":
			if not (p[1] in WorldState.permanent_perks):
				WorldState.permanent_perks.append(p[1])
		"finish":
			WorldState.finish_session()
		"say":
			# say:<text> — what the game says in passing (the speech bubble over the head); speak:<text> — the player's own line
			HUD.show_feedback(p[1].replace("_", " "))
			await _frames(2)
		"speak":
			HUD.show_dialogue(p[1].replace("_", " "), "", false, 30.0)
			await _frames(2)
			var sp = _player()
			print("speak: bubble %s (tail %s) over the head at screen %s; player faces %s" % [HUD.dialogue_panel.get_global_rect(), HUD.dialogue_tail.visible if HUD.dialogue_tail != null else "-",
				get_viewport().get_canvas_transform() * sp.drawn_head_top_position() if sp != null and sp.has_method("drawn_head_top_position") else "-", sp.facing_sign() if sp != null and sp.has_method("facing_sign") else "-"])
		"hud":
			if HUD.has_method(p[1]):
				HUD.call(p[1])
			await _frames(1)
		"journal":
			# journal:<tab> opens the diary on a tab (0 Story, 1 Quests, 2 Map, 3 Codex); journal:x closes it
			if p[1] == "x":
				HUD.character_panel.close()
			else:
				HUD.character_panel.open()
				HUD.character_panel._pick_tab(int(p[1]))
				if p.size() > 2:
					HUD.character_panel.book.light(":".join(p.slice(2)))
			await _frames(3)
		"notes":
			WorldState.wallet_unlocked = true
			WorldState.wallet_balance = int(p[1])
			HUD.refresh_inventory()
		"shop":
			# the merchant's page, over whatever scene is current (the real ShopUI scene, the real stock for the floor)
			if _shop == null or not is_instance_valid(_shop):
				_shop = load("res://scenes/shop_ui.tscn").instantiate()
				get_tree().root.add_child(_shop)
			if p[1] == "x":
				_shop.close()
			elif p[1] == "take":
				var card = _shop.upgrades_box.find_children("Card_*", "", true, false)[0]
				_shop._on_card_chosen(card.name.substr(5), card)
			elif p[1] == "tab":
				_shop._show_tab(p[2], true)
			elif p[1] == "buy":
				_shop._on_buy_pressed(int(p[2]))
			else:
				_shop.open(WorldState.current_floor, "Well, well. Look who it is.")
				if p[1] == "wares":
					WorldState.resolve_upgrade_offer(WorldState.current_floor, "")
					_shop._show_tab("shop")
			await _frames(2 if p[1] in ["take", "buy"] else 40)
		"bench":
			# the workbench, over whatever scene is current: bench:upgrade|repair|salvage opens it on a tab, bench:x closes it (give a weapon first: give:001)
			if _bench == null or not is_instance_valid(_bench):
				_bench = load("res://scripts/workbench_ui.gd").new()
				get_tree().root.add_child(_bench)
			if p[1] == "x":
				_bench.close()
			else:
				if not _bench.visible:
					_bench.open()
				_bench.show_tab(p[1])
			await _frames(40)
		"loot":
			var lu = get_tree().get_first_node_in_group("loot_ui")
			if lu == null:
				push_warning("scene_capture: no loot panel in this scene")
			elif p[1] == "x":
				lu.leave()
			else:
				WorldState.set_anchor_item(p[1], p[2], p[3])
				WorldState.set_anchor_amount(p[1], p[2], 1)
				if p.size() > 4:
					WorldState.is_scavenge_mode = true
					var an: Node = null
					for cand in get_tree().get_nodes_in_group("scavenge_anchor"):
						if str(cand.name) == p[2]:
							an = cand                                 # the real node, as Interactable._open_loot hands it over
					lu.open(p[3], p[2], p[1], an)
					lu.reveal_time = 1000.0                               # hold the search where it is for the frame (the word fills as reveal_timer / reveal_time)
					lu.reveal_timer = lu.reveal_time * float(p[4])
					lu.search_word.set_progress(lu.reveal_timer, lu.reveal_time)
				else:
					WorldState.mark_anchor_searched(p[1], p[2])
					lu.open(p[3], p[2], p[1])
			if p.size() > 5 and p[5] == "rec":             # loot:<apt>:<anchor>:<item>:<progress>:rec — keep a shot of each of the next 30 frames (the turn toward the node and the search's first moves)
				for _i in 30:
					await _shot()
			else:
				await _frames(30)
		"wear":
			# wear the selected item to <frac> of its durability (for the in-hand box's outline)
			var wi = WorldState.get_instance_at(HUD.selected_slot)
			if wi != null:
				wi.current_durability = int(round(wi.get_max_durability() * float(p[1])))
				HUD.refresh_inventory()
		"scrap":
			WorldState.scrap_unlocked = true
			WorldState.scrap = int(p[1])
			HUD.refresh_inventory()
		"arrived":
			WorldState.on_floor_arrived(int(p[1]))
		"floor":
			WorldState.current_floor = int(p[1])
		"run":
			WorldState.current_run = int(p[1])
		"ws":
			# ws:<property>:<value> — set any WorldState field (ints/floats/bools parsed, else a string)
			var v: String = p[2] if p.size() > 2 else ""
			var cur = WorldState.get(p[1])
			if typeof(cur) == TYPE_INT:
				WorldState.set(p[1], int(v))
			elif typeof(cur) == TYPE_FLOAT:
				WorldState.set(p[1], float(v))
			elif typeof(cur) == TYPE_BOOL:
				WorldState.set(p[1], v == "1" or v == "true")
			else:
				WorldState.set(p[1], v)
		"quest":
			# quest:<id>:<stage> — put a quest at a stage (its place is picked if it has none)
			Quests.site(p[1])
			Quests.state_of(p[1])["stage"] = p[2]
			Quests.state_of(p[1])["started"] = true
			await _frames(1)
		"prop":
			# prop:<group>:<node path from the group's first member, "." for the member itself>:<property>:<value> — set a property on a node of the scene (bool / int / float parsed by its type, else a string): to take ONE part of a thing away and measure the rest
			# (e.g. prop:flyer:AnimatedSprite2D:visible:0 hides a Seam's body and leaves its light)
			var pm = get_tree().get_first_node_in_group(p[1])
			var pn: Node = pm.get_node_or_null(p[2]) if pm != null else null
			if pn == null:
				push_warning("scene_capture: prop: no node " + p[2] + " under the first member of group " + p[1])
			else:
				var pv: String = p[4] if p.size() > 4 else ""
				var pcur = pn.get(p[3])
				if pcur == null:
					push_warning("scene_capture: prop: " + str(pn) + " has no property " + p[3])
				elif typeof(pcur) == TYPE_BOOL:
					pn.set(p[3], pv == "1" or pv == "true")
				elif typeof(pcur) == TYPE_INT:
					pn.set(p[3], int(pv))
				elif typeof(pcur) == TYPE_FLOAT:
					pn.set(p[3], float(pv))
				elif typeof(pcur) == TYPE_COLOR:
					pn.set(p[3], Color.from_string(pv, Color.WHITE))           # "ff00ff" / "#ff00ff"
				else:
					pn.set(p[3], pv)
			await _frames(1)
		"borderwatch":
			# borderwatch:<right|left>:<edge_x|down|up>[:<y0>:<y1>] - the edge is a world x, or `down` / `up`: the post's inner edge the descent / the climb is cut at, with the rows of the wall that
			# crossing's pan frame shows it on (StairPan's own constants, so the tool never repeats a number: the climb's wall is the floor it leaves, the descent's the floor it arrives on, one band lower)
			var bw_edge: float = float(p[2])
			var bw_y0 := -1.0e9
			var bw_y1 := 1.0e9
			if p[2] == "down":
				bw_edge = StairPan.DOWN_POST_X_RIGHT if p[1] == "right" else StairPan.DOWN_POST_X_LEFT
				bw_y0 = StairPan.DOWN_OPENING_TOP + StairPan.FLOOR_BAND_H + StairPan.SPACING_ADJUST
				bw_y1 = bw_y0 + BW_WALL_H
			elif p[2] == "up":
				bw_edge = StairPan.UP_POST_X_RIGHT if p[1] == "right" else StairPan.UP_POST_X_LEFT
				bw_y0 = StairPan.UP_OPENING_TOP
				bw_y1 = bw_y0 + BW_WALL_H
			if p.size() > 4:
				bw_y0 = float(p[3])
				bw_y1 = float(p[4])
			_bw_y0 = bw_y0
			_bw_y1 = bw_y1
			_borderwatch_start(p[1], bw_edge)
			await _frames(1)
		"setting":
			# setting:<property>:<value> — set a SettingsManager field IN MEMORY (bool / int / float parsed by the field's own type, else a string); nothing is written to the settings file
			var sv: String = p[2] if p.size() > 2 else ""
			var scur = SettingsManager.get(p[1])
			if scur == null:
				push_warning("scene_capture: SettingsManager has no field " + p[1])
			elif typeof(scur) == TYPE_BOOL:
				SettingsManager.set(p[1], sv == "1" or sv == "true")
			elif typeof(scur) == TYPE_INT:
				SettingsManager.set(p[1], int(sv))
			elif typeof(scur) == TYPE_FLOAT:
				SettingsManager.set(p[1], float(sv))
			else:
				SettingsManager.set(p[1], sv)
			print("setting %s = %s" % [p[1], str(SettingsManager.get(p[1]))])
			await _frames(1)
		"touch":
			SettingsManager.set_touch_mode("on" if p.size() < 2 or p[1] != "off" else "off")   # touch:on / touch:off — the phone overlay
			await _frames(2)
		"hp":
			WorldState.player_health = int(p[1])
			if _player() != null and _player().has_method("dev_set_health_state"):
				_player().dev_set_health_state(int(p[1]))
		"god":
			# god:1 / god:0 — god mode on or off (round 53s: the banister's jump costs health, and so lands on his backside, only outside it; inside it the landing is the squat)
			WorldState.god_mode = p.size() > 1 and p[1] == "1"
		"kill":
			WorldState.god_mode = false
			var pl = _player()
			if pl != null and pl.has_method("_die"):
				pl._die()           # the real death path (anim → Game.game_over)
			await _frames(1)
		"tell":
			# tell:<group>:<alert|search|fear>[:<seconds>] — hang that mark ("!" "?" "…") over every live member of a group that carries one (round 54b: to look at where a tell sits against the head it belongs to).
			# NB the tutorial's teaching beats PAUSE the tree, and a tell pops in on its own clock: look at one in a run without the tutorial (--tutorial=0)
			var marked: Array = []
			for n in get_tree().get_nodes_in_group(p[1]):
				if not is_instance_valid(n):
					continue
				var t = n.get("ai_tell")
				if t == null:
					t = n.get("tell")
				if t != null and is_instance_valid(t):
					t.show_mark(p[2], float(p[3]) if p.size() > 3 else 30.0)
					marked.append([n, t])
			await _frames(2)
			var ct: Transform2D = get_viewport().get_canvas_transform()
			for m in marked:
				if is_instance_valid(m[0]) and is_instance_valid(m[1]):
					print("tell: %s '%s' shown=%s visible_in_tree=%s world %s -> screen %s (actor %s at world %s -> screen %s)" % [m[0].name, m[1].kind, m[1].is_showing(), m[1].is_visible_in_tree(), m[1].global_position, ct * m[1].global_position, m[0].name, m[0].global_position, ct * m[0].global_position])
		"hit":
			# hit:<group>[:<amount>[:<type>]] — damage the first live member of a group as a swing would (default 99, "bludgeon"): to look at a death (the Bloated's burst and the halves that come out of it)
			for n in get_tree().get_nodes_in_group(p[1]):
				if is_instance_valid(n) and n.has_method("receive_damage") and n.get("is_dead") != true:
					n.receive_damage(int(p[2]) if p.size() > 2 else 99, p[3] if p.size() > 3 else "bludgeon")
					break
			await _frames(1)
		"press":
			# press:<words> — press the F1 menu's button whose label has these words in it (no commas or colons)
			var hit: Array = get_tree().get_first_node_in_group("dev_menu").find_children("*", "Button", true, false).filter(func(b): return p[1] in b.text and not b.disabled)
			if hit.is_empty():
				print("unknown step: no button \"%s\" to press" % p[1])
			else:
				hit[0].pressed.emit()
			await _frames(2)
		"call":
			var n = get_tree().get_first_node_in_group(p[1])
			if n != null and n.has_method(p[2]):
				if p.size() > 3:
					if p[3].is_valid_int():
						n.call(p[2], int(p[3]))   # "0" → 0 for int params
					else:
						n.call(p[2], p[3])
				else:
					n.call(p[2])
			await _frames(1)
		"drop":
			# drop:<slot> — discard an inventory slot to the world (the pack ring's Delete / right-click Drop)
			HUD.discard_slot(int(p[1]))
			await _frames(1)
		"breach":
			WorldState.set_door_state(p[1], WorldState.DoorState.BREACHED)
			await _frames(1)
		"anchor":
			# anchor:<apartment>:<anchor>:<item id> — give a node something to hold (set before the scene loads)
			WorldState.set_anchor_item(p[1], p[2], p[3])
			WorldState.set_anchor_amount(p[1], p[2], 1)
			await _frames(1)
		"search":
			# search:<apartment>:<anchor> — mark a node searched and open its furniture (the loot panel's own call)
			WorldState.mark_anchor_searched(p[1], p[2])
			get_tree().call_group("open_furniture", "on_searched", p[1], p[2])
			await _frames(1)
		"people":
			# people[:<x0>:<x1>[:<size>]] — the look-test neighbours (assets/people, scripts/people_preview.gd) walking about on the player's feet line in the current scene
			var host_p = get_tree().current_scene
			var pl_p = _player()
			if host_p != null and pl_p != null:
				var x0p: float = float(p[1]) if p.size() > 1 else pl_p.global_position.x - 260.0
				var x1p: float = float(p[2]) if p.size() > 2 else pl_p.global_position.x + 260.0
				var made: Array = PeoplePreview.spawn_all(host_p, pl_p.global_position.y + 33.0, x0p, x1p, float(p[3]) if p.size() > 3 else 1.0, p[4] if p.size() > 4 else "neighbours")
				print("people: %d on feet line %.0f (player at %s)" % [made.size(), pl_p.global_position.y + 33.0, pl_p.global_position])
			await _frames(1)
		"npc":
			# npc:<role>:<weapon|->:<look>:<dx>[:<pose>] — see the header
			var pl_n = _player()
			var host_n = get_tree().current_scene
			if pl_n != null and host_n != null:
				var key_n := "capture:%d" % Time.get_ticks_usec()
				var at_n: float = float(p[4].substr(1)) if p[4].begins_with("@") else pl_n.global_position.x + float(p[4])
				var rec_n := {"key": key_n, "role": p[1], "floor": WorldState.current_floor, "apt": "", "look": int(p[3]), "weapon": "" if p[2] == "-" else p[2], "ammo": 6, "gift": "006", "gift_n": 0,
					"hp": 8, "max_hp": 8, "dead": false, "x": -1.0, "post": at_n, "post_kind": "", "spot": 0.5, "met": 0, "aided": false, "calm": false, "gave": false, "quest": ""}
				WorldState.survivors[key_n] = rec_n
				var who_n: Survivor = Survivor.spawn(host_n, rec_n, pl_n.global_position.y + 33.0, at_n)
				if p.size() > 5:
					who_n.set_physics_process(false)
					who_n.animated_sprite.face(-1.0 if at_n > pl_n.global_position.x else 1.0)
					who_n.animated_sprite.show_held(true)
					if not who_n.animated_sprite.sprite_frames.has_animation(p[5]):
						print("unknown step: npc has no pose \"%s\" (%s)" % [p[5], " ".join(who_n.animated_sprite.sprite_frames.get_animation_names())])      # (pose() passes over a name it does not know, and the picture then shows somebody standing)
					who_n.animated_sprite.pose(p[5], true)
			await _frames(1)
		"resident":
			# resident:<temper>:<weapon|->:<look>:<dx> — see the header
			var pl_r = _player()
			if pl_r != null:
				var rec_r := {"temper": p[1], "look": int(p[3]), "weapon": "" if p[2] == "-" else p[2], "goods": [{"id": "006", "amount": 0}], "hp": 4, "dead": false, "x": pl_r.global_position.x + float(p[4]),
					"spot": 0.5, "violent": false, "warned": 0, "traded": false, "met": 0, "lash": false, "turn": false, "searches": 0, "script": ""}
				load("res://scripts/resident_npc.gd").spawn(get_tree().current_scene, WorldState.current_apartment_id, rec_r, "left")
			await _frames(1)
		"talkto":
			# talkto[:<answer>[+<answer>...]] — talk to the resident here and give those answers (ids of ResidentWord.menu: need, give, trade, good:0 as good=0 ...)
			var who_t = get_tree().get_first_node_in_group("resident_npc")
			if who_t != null:
				who_t._enter_t = 0.0
				who_t.settled = true
				who_t.state = "wary"
				if who_t.talk() == "":
					print("unknown step: they will not talk")
				for ans in (p[1].split("+") if p.size() > 1 else []):
					var id_t: String = str(ans).replace("=", ":")
					if id_t == "give":
						WorldState.add_to_inventory(who_t.rec["need"])
						who_t._open_menu("")
					who_t._on_choice(who_t._menu.map(func(c): return c["id"]).find(id_t))
			await _frames(1)
		"walker":
			# walker:<stage>[:<dx>[:talk]] — quest 007's neighbour at that stage, <dx> px from the player in this corridor or flat; `talk` = and speaking to you
			var beside := _player()
			Quests.site("walk")
			Quests.state_of("walk")["started"] = p[1] != "offer"
			QuestWalk._go(p[1])
			var there: Node = get_tree().current_scene
			var in_flat: bool = there.has_method("exit_walk_points")
			QuestWalk._put(WorldState.current_floor, str(there.get("apartment_id")) if in_flat else "", beside.global_position.x + float(p[2] if p.size() > 2 else "-44"))
			var neighbour := Survivor.spawn(there, QuestWalk._record(), there.ROOM_FEET_Y if in_flat else Survivor.FEET_CORRIDOR, float(QuestWalk.at()["x"]))
			await _frames(3)
			if p.size() > 3:
				neighbour.talk()
			await _frames(2)
		"playanim":
			# playanim:<name> — the player's own processing off, its sprite playing ONE animation (to look at the art in the real scene)
			var pl_a = _player()
			if pl_a != null:
				pl_a.set_physics_process(false)
				pl_a.set_process(false)
				var spr_a: AnimatedSprite2D = pl_a.get_node("AnimatedSprite2D")
				spr_a.play(p[1])
			await _frames(1)
		"apt":
			# apt:<id> — make that the current apartment (then `scene:res://scenes/room.tscn` opens it)
			WorldState.current_apartment_id = p[1]
			await _frames(1)
		"haspack":
			# haspack — the player owns the backpack (it is an in-world item since round 27), so the pack steps work
			WorldState.has_backpack = true
			await _frames(1)
		"healthy":
			# healthy — clear any dying state (a capture spawn can start with it carried over) BEFORE the scene that spawns the player
			WorldState.is_dying = false
			WorldState.dying_timer = 0.0
			WorldState.player_health = 0
			await _frames(1)
		"nodead":
			# nodead — remove every enemy from the scene (to look at the player alone)
			for z in get_tree().get_nodes_in_group("zombie"):
				if is_instance_valid(z):
					z.queue_free()
			await _frames(2)
		"hidein":
			# hidein:<inside|in|behind|dark|flat> — the player walks into the FIRST hiding place of that kind in this scene and hides (the real piece, the real cover)
			var pl_i = _player()
			var found: Node = null
			var all: Array = []
			var stack: Array = [get_tree().current_scene]
			while not stack.is_empty():
				var n = stack.pop_back()
				if n == null:
					continue
				if n.get_script() != null and n.has_method("hide_x") and n.get("how") != null:
					all.append(n)
				for ch in n.get_children():
					stack.append(ch)
			var skip: int = int(p[2]) if p.size() > 2 else 0       # hidein:<kind>:<n> — the n-th place of that kind (0 = first)
			for n in all:
				var kind: String = "flat" if n.get("stands") == true else str(n.get("how"))
				if kind == p[1]:
					if skip <= 0:
						found = n
						break
					skip -= 1
			var kinds: Array = []
			for n in all:
				kinds.append(("flat" if n.get("stands") == true else str(n.get("how"))) + "/" + str(n.get("piece_id")))
			print("hidein %s: %d hiding places in the scene %s, %s" % [p[1], all.size(), str(kinds), "found" if found != null else "NONE of that kind"])
			if pl_i != null and found != null:
				pl_i.global_position.x = (found as Node2D).global_position.x + 30.0
				await _frames(3)
				pl_i.is_dying = false      # (a capture spawn can start in the dying state: the hiding rules refuse that)
				WorldState.is_dying = false
				var ok_i: bool = pl_i.enter_hide(found)
				print("  enter_hide -> %s (spot x %.0f, player x %.0f, cutscene %s)" % [str(ok_i), (found as Node2D).global_position.x, pl_i.global_position.x, str(pl_i.is_cutscene)])
				print("  flags: hide %s back %s balc %s dead %s dying %s lash %s listen %s switch %s pack %s esc %s" % [str(pl_i.hide_spot), str(pl_i.back_spot), str(pl_i.on_balcony_plane), str(pl_i.is_dead), str(pl_i.is_dying), str(pl_i.is_lashing), str(pl_i.is_listening), str(pl_i.is_switching_mode), str(pl_i.pack_phase), str(pl_i.escaping)])
			await _frames(40)
		"who":
			print("character: %s (run %d)" % [WorldState.current_character(), WorldState.current_run])
			await _frames(1)
		"dz":
			# dz[:<n>[:<dx>]] — print this scene's dark zones (scripts/dark_zones.gd) and put the player in the centre of the n-th one (0 = first), `dx` px along; nothing if the scene has none (a lit run)
			var dzn: DarkZones = DarkZones.of(get_tree().current_scene)
			var pl_d = _player()
			if dzn == null:
				print("dz: no dark zones in this scene (ambient lum %.3f)" % LightSense.lum(WorldState.ambient_color(WorldState.current_floor)))
			else:
				print("dz: %d zones %s, dispel %s, band y %.0f..%.0f" % [dzn.zones.size(), str(dzn.zones), str(dzn.dispel), dzn.y_top, dzn.y_bottom])
				var k_d: int = int(p[1]) if p.size() > 1 else 0
				if pl_d != null and k_d < dzn.zones.size():
					var mid_d: float = 0.5 * (float(dzn.zones[k_d]["c0"]) + float(dzn.zones[k_d]["c1"])) + (float(p[2]) if p.size() > 2 else 0.0)
					pl_d.global_position.x = dzn.to_global(Vector2(mid_d, 0.0)).x
			await _frames(3)
		"newjoe":
			# newjoe[:<dir>] — swap the player's "idle" for the 8-frame idle strip of the hand-drawn Joe (assets/players/joe_v2/idle.png, 108 px cells) so it can be looked at in the real scene beside the old art; `newjoe:off` leaves it
			var pl_n = _player()
			if pl_n != null and not (p.size() > 1 and p[1] == "off"):
				var spr_n: AnimatedSprite2D = pl_n.get_node("AnimatedSprite2D")
				var sf_n: SpriteFrames = spr_n.sprite_frames.duplicate()
				sf_n.clear("idle")
				var atlas_n: Texture2D = load("res://assets/players/joe_v2/idle.png")
				for i_n in range(8):
					var at_n := AtlasTexture.new()
					at_n.atlas = atlas_n
					at_n.region = Rect2(i_n * 108, 0, 108, 108)
					sf_n.add_frame("idle", at_n, 1.0 if i_n != 3 else 0.4)
				sf_n.set_animation_speed("idle", 3.0)
				sf_n.set_animation_loop("idle", true)
				spr_n.sprite_frames = sf_n
				spr_n.play("idle")
			await _frames(1)
		"handjoe":
			# handjoe:<on|off> — switch PlayerRig.hand_drawn_joe (the hand-drawn Joe, on by default) BEFORE the scene that spawns the player, to compare it with the procedural Joe in the same sequence
			PlayerRig.hand_drawn_joe = not (p.size() > 1 and p[1] == "off")
			await _frames(1)
		"cast":
			# cast:<joe|vivianne|alex|amina> — draw the player on screen as that character, whoever this run belongs to (the look only: name, traits and story stay the run's)
			var pl_ca = _player()
			var ch := ""
			for id in PlayerRig.KEYS:
				if p.size() > 1 and PlayerRig.KEYS[id] == p[1]:
					ch = id
			if pl_ca == null or ch == "":
				push_warning("cast: no player, or nobody called that (joe / vivianne / alex / amina)")
			else:
				PlayerRig.apply(pl_ca, pl_ca.animated_sprite, ch)
			await _frames(1)
		"lineup":
			# lineup[:<animation>[:<gap>]] — the four of them side by side on the player's line, from the player to the right (Joe, Vivianne, Amina, Alex), each playing that strip of theirs (default idle) in the scene's own
			# light; the player's own figure is hidden
			var pl_li = _player()
			if pl_li != null:
				var gap: float = float(p[2]) if p.size() > 2 else 56.0
				var li_anim: String = p[1] if p.size() > 1 else "idle"
				var foot: float = pl_li.feet_position().y
				for k in range(4):
					var who_li := Node2D.new()                  # (somebody whose origin is their feet, so that the shadow under them is the game's own)
					who_li.z_index = 1
					pl_li.get_parent().add_child(who_li)
					who_li.global_position = Vector2(pl_li.global_position.x + gap * float(k), foot - preload("res://scripts/enemy_feet.gd").PLAYER_DRAWN_ABOVE_COLLISION)
					var li := AnimatedSprite2D.new()
					li.sprite_frames = HandDrawnOverlay.frames_for(["joe", "vivianne", "amina", "alex"][k], PlayerRig.joe_walk, PlayerRig.joe_run, true)
					li.position = Vector2(0.0, -54.0)
					who_li.add_child(li)
					li.play(li_anim)
					GroundShadow.attach_at_origin(who_li, li, NeighbourRig.SHADOW)
				pl_li.visible = false
			await _frames(2)
		"hideplayer":
			# hideplayer — the player's sprite is not drawn (to lay a mock-up of another figure over the real scene)
			var pl_h = _player()
			if pl_h != null:
				pl_h.visible = false
			await _frames(1)
		"thing":
			# thing:<x>:<kind>:<anim>[:<left>] — an enemy of that kind with its AI switched off, playing ONE animation on the player's feet line (to look at the art in the real scene)
			var host_t = get_tree().current_scene
			var pl_t = _player()
			if host_t != null and pl_t != null:
				var zt = load("res://scenes/enemy_zombie_%s.tscn" % p[2]).instantiate()
				host_t.add_child(zt)
				var lane_t: float = pl_t.lane_position().y if pl_t.has_method("lane_position") else pl_t.global_position.y
				zt.global_position = Vector2(float(p[1]), lane_t - 17.0)
				zt.set_physics_process(false)
				zt.set_process(false)
				var spr_t: AnimatedSprite2D = zt.get_node("AnimatedSprite2D")
				spr_t.flip_h = p.size() > 4 and p[4] == "left"
				spr_t.play(p[3])
				print("thing %s: pos %s visible %s anims %s frame %s" % [p[2], str(zt.global_position), str(zt.visible), str(spr_t.sprite_frames.get_animation_names() if spr_t.sprite_frames else null), str(spr_t.frame)])
			await _frames(1)
		"zombie":
			# zombie:<x> — a standard zombie standing at world x on the player's walking line in the current scene (to see it pass a hiding player)
			var host = get_tree().current_scene
			var pl2 = _player()
			if host != null and pl2 != null:
				var z = load("res://scenes/enemy_zombie_%s.tscn" % (p[2] if p.size() > 2 else "standard")).instantiate()
				host.add_child(z)
				# on the walking line: a hidden player stands RAISED in a tub, so their own y is not the floor (that put the first render's dead thing on an 'upper plane')
				var lane_y: float = pl2.lane_position().y if pl2.has_method("lane_position") else pl2.global_position.y
				z.global_position = Vector2(float(p[1]), lane_y - 17.0)
			await _frames(1)
		"anchors":
			# list the scavenge nodes in the current scene (name, screen position) — to pick one for a `loot:` step
			for n in get_tree().get_nodes_in_group("scavenge_anchor"):
				if n is Node2D:
					print("anchor ", n.name, " at ", get_viewport().get_canvas_transform() * (n as Node2D).global_position)
			await _frames(1)
		"flats":
			# flats:<room type> — which flats of the current floor hold that room, and where (to pick one for a capture)
			for i in range(1, 6):
				var fid := "%d%02d" % [WorldState.current_floor, i]
				var lay: Array = WorldState.get_apartment_layout(fid)
				if p.size() < 2 or p[1] in lay:
					print("flat ", fid, " ", lay, " door ", WorldState.get_door_state(fid) if WorldState.has_method("get_door_state") else "?")
			await _frames(1)
		"spots":
			# list the hiding places of the current scene (piece, how, world x)
			for sp in get_tree().get_nodes_in_group("stealth_spot"):
				print("spot ", sp.get("piece_id"), " how ", sp.get("how"), " x ", (sp as Node2D).global_position.x, " variant ", sp.get("variant"))
			await _frames(1)
		"hidein":
			# hidein:<piece id or way> — put the player at the first hiding place of that kind and hide them there
			var pl2 = get_tree().get_first_node_in_group("player")
			for sp in get_tree().get_nodes_in_group("stealth_spot"):
				if p.size() < 2 or String(sp.get("piece_id")) == p[1] or String(sp.get("how")) == p[1]:
					if pl2 != null and pl2.has_method("enter_hide"):
						pl2.global_position.x = (sp as Node2D).global_position.x + (0.0 if p.size() < 3 else (-22.0 if p[2] == "l" else 22.0))      # hidein:against:l|r = from that side of the doorway
						await _frames(2)
						print("hidein ", sp.get("piece_id"), " -> ", pl2.enter_hide(sp))
					break
			await _frames(1)
		"lightsout":
			# put out every light of the scene but the player's own (a floor with its power gone)
			var pl3 = get_tree().get_first_node_in_group("player")
			var sc3 = get_tree().current_scene
			if sc3 != null:
				for l in sc3.find_children("*", "PointLight2D", true, false):
					if pl3 == null or not pl3.is_ancestor_of(l):
						l.enabled = false
			await _frames(1)
		"face":
			# face:<left|right> — turn the player
			var pl4 = get_tree().get_first_node_in_group("player")
			if pl4 != null and p.size() > 1:
				pl4.animated_sprite.flip_h = p[1] == "left"
			await _frames(1)
		"use":
			# use:<slot> — Player.use_item(slot): what the use key / a double-click does
			var pl5 = get_tree().get_first_node_in_group("player")
			if pl5 != null and p.size() > 1:
				pl5.use_item(int(p[1]))
			await _frames(1)
		"torch":
			# torch:<on|off> — a charged torch in the pack if there is none (one is given), then switch it on / off: its beam, in the real scene
			var plt = get_tree().get_first_node_in_group("player")
			if plt != null and p.size() > 1:
				var tslot := -1
				for ti_i in WorldState.inventory.size():
					var tit = WorldState.inventory[ti_i]
					if tit != null and tit.item_id == "015":
						tslot = ti_i
						break
				if tslot < 0:
					var tnew := ItemInstance.new()
					tnew.setup("015")
					tnew.charge = 80.0
					WorldState.inventory.append(tnew)
					tslot = WorldState.inventory.size() - 1
					HUD.refresh_inventory()
				if (p[1] == "on") != plt.torch_lit():
					plt.use_item(tslot)
			await _frames(3)
		"eval":
			var sc = get_tree().current_scene
			if sc != null and sc.has_method(p[1]):
				sc.call(p[1])
			await _frames(1)
		"pry":
			# pry:<down|up> — stand at this floor's barricaded stairwell and finish the pry (`rec:` after it for the collapse)
			for st in get_tree().current_scene.get_children():
				if st.has_method("_barricade_heap") and st.process_mode != Node.PROCESS_MODE_DISABLED and st.direction == p[1] and st._barricade_heap() != null:
					_player().global_position.x = st.global_position.x
					await _frames(4)
					st._begin_pry(false)
					if p.size() > 2:                    # pry:down:<seconds left>
						st.pry_timer = float(p[2])
					HUD.hide_dialogue()
					return
			push_warning("scene_capture: no barricade " + p[1])
		_:
			push_warning("scene_capture: unknown step " + step)


## borderwatch: watch every frame drawn from now on (the signal fires after each draw, whatever the steps are doing).
func _borderwatch_start(side: String, edge: float) -> void:
	if side != "right" and side != "left":
		push_warning("scene_capture: borderwatch: the side is right or left, not " + side)
		return
	_bw_side = side
	_bw_edge = edge
	var pl: Node = _player()
	if pl != null:
		pl.modulate = BW_KEY_TINT                                      # the whole figure (body, hand-drawn overlay, anything hung on him) goes the key colour
	else:
		push_warning("scene_capture: borderwatch: no player to tint - run it after the floor is loaded")
	var hud: Node = get_node_or_null("/root/HUD")
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = false                           # the portrait's blood is a key-coloured red too, and a HUD pixel has no world x
	if not RenderingServer.frame_post_draw.is_connected(_borderwatch_frame):
		RenderingServer.frame_post_draw.connect(_borderwatch_frame)


func _borderwatch_frame() -> void:
	if _bw_side == "" or not StairPan.panning:
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var data: PackedByteArray = img.get_data()
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var inv: Transform2D = ct.affine_inverse()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if _bw_size_note == "":
		_bw_size_note = "image %dx%d, viewport %dx%d, canvas scale %.3f" % [w, h, int(vs.x), int(vs.y), ct.x.x]
		if int(vs.x) != w or int(vs.y) != h:
			push_warning("scene_capture: borderwatch: the image is not the viewport's size - the world mapping would be off")
	_bw_frames += 1
	var sx_edge: float = (ct * Vector2(_bw_edge, 0.0)).x
	var right: bool = _bw_side == "right"
	# the forbidden columns: those whose centre maps to a world x beyond the edge (0.01 px of slack for float noise)
	var scale_x: float = ct.x.x
	var slack: float = 0.01 * absf(scale_x)
	var x0: int = 0
	var x1: int = w
	if right:
		x0 = clampi(int(floor(sx_edge + slack - 0.5)) + 1, 0, w)
	else:
		x1 = clampi(int(ceil(sx_edge - slack - 0.5)), 0, w)
	var leaks := 0
	var far_world: float = _bw_edge
	var seen := 0
	# the rows: those whose centre maps into the wall's rows (world y0 .. y1)
	var r0: int = clampi(int(ceil((ct * Vector2(0.0, _bw_y0)).y - 0.5)), 0, h)
	var r1: int = clampi(int(ceil((ct * Vector2(0.0, _bw_y1)).y - 0.5)), 0, h)
	# the allowed side, a sample is enough to see him: the 400 px of columns beside the edge, every 2nd pixel of every 2nd row
	var a0: int = maxi(0, x0 - 400) if right else x1
	var a1: int = x0 if right else mini(w, x1 + 400)
	for y in range(r0, r1):
		var row: int = y * w * 4
		if y % 2 == 0:
			for x in range(a0, a1, 2):
				var i: int = row + x * 4
				if data[i + 1] <= 1 and ((data[i] >= 24 and data[i + 2] >= 24) or data[i] >= 96 or data[i + 2] >= 96):    # a key pixel: red AND blue lit, NO green (or one of them very bright: a hit flash takes the blue out)
					seen += 1
		for x in range(x0, x1):                                        # the forbidden side: every pixel
			var j: int = row + x * 4
			if data[j + 1] <= 1 and ((data[j] >= 24 and data[j + 2] >= 24) or data[j] >= 96 or data[j + 2] >= 96):
				leaks += 1
				var wx: float = (inv * Vector2(x + 0.5, y + 0.5)).x
				if (right and wx > far_world) or (not right and wx < far_world):
					far_world = wx
	_bw_seen += seen
	if seen > 0 or leaks > 0:
		_bw_seen_frames += 1
	if leaks > 0:
		_bw_leaks += leaks
		_bw_leak_frames += 1
		if leaks > _bw_worst_n:
			_bw_worst_n = leaks
			_bw_worst = _bw_frames
			_bw_far = far_world
			img.save_png("%s/leak_worst.png" % _out)


func _borderwatch_report() -> int:
	if _bw_side == "":
		return 0
	var verdict := "CLEAN"
	var code := 0
	if _bw_frames == 0 or _bw_seen == 0:
		verdict = "BLIND - the watch never saw the figure (no pan ran, or the tint did not take): this proves nothing"
		code = 1
	elif _bw_leaks > 0:
		verdict = "LEAK"
		code = 1
	var far_note: String = "  furthest=%.2f" % _bw_far if _bw_leaks > 0 else ""
	print("borderwatch: %s  side=%s edge=%.1f rows=%.0f..%.0f  pan_frames=%d (with the figure in them: %d)  key_px_seen_on_the_allowed_side=%d  key_px_beyond_the_edge=%d in %d frames%s  [%s]" % [
		verdict, _bw_side, _bw_edge, _bw_y0, _bw_y1, _bw_frames, _bw_seen_frames, _bw_seen, _bw_leaks, _bw_leak_frames, far_note, _bw_size_note])
	if _bw_leaks > 0:
		print("borderwatch: the worst frame (pan frame %d, %d px) is saved as %s/leak_worst.png" % [_bw_worst, _bw_worst_n, _out])
	return code


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/f%03d.png" % [_out, _n])
	_n += 1
	await get_tree().process_frame


func _key(key_name: String) -> void:
	var ev := InputEventKey.new()
	ev.keycode = OS.find_keycode_from_string(key_name)
	ev.physical_keycode = ev.keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


func _action(action: String, frames: int) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in frames:
		if frames > 1 and i % 10 == 0:
			await _shot()
		else:
			await _frames(1)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)
