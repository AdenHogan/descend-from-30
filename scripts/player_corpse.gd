class_name PlayerCorpse
extends Area2D

# The recoverable body of a PREVIOUS character (STORE_DESIGN step 7). Placed by
# WorldState.spawn_player_corpse_into at the recorded death spot; the current character walks
# up and [E]/clicks to loot it — notes credited to the wallet, items restored to inventory
# (see WorldState.recover_player_corpse). Items that don't fit stay on the body for a return
# trip; an emptied body stays where it lies, with nothing left to search. Built in code (no .tscn): an Area2D with a runtime CollisionShape2D, mirroring the
# world_drop interact pattern (prompt on approach, E or click to take).

const PICKUP_RANGE := 44.0
const GLOW_RANGE := 90.0
const FL := preload("res://scripts/floor_lighting.gd")
const STOWED := preload("res://assets/neighbours/stowed.png")      # (held here: a texture loaded inside _draw and let go is drawn as a blank white panel)

var corpse_key: String = ""
var character: String = ""             # the fallen one's character id (WorldState.run_character of their run, set where the body is placed): the body is the last frame of their own death clip
var face_left: bool = false             # which way they faced when they fell (the clip lies head to the right; the picture is mirrored for a fall facing left)
var _body_tex: Texture2D = null
var drawn_rect := Rect2()               # where the last draw put Joe's picture (empty while the placeholder is what is drawn) ...
var drawn_mirrored := false             # ... and whether it was mirrored about x = 0 (a fall facing left): a test reads both, since a drawing itself cannot be asserted on

var spent := false                      # everything has been taken: it only lies there
var drawn_worn: Array = []             # what the last draw put on them, as [item, place] (a test reads it)

var player: Node2D = null
var player_nearby: bool = false
var _t: float = 0.0
var _light: PointLight2D = null


func _ready() -> void:
	z_index = 0                                  # a body lies on the floor layer, under the living
	_body_tex = body_texture()
	add_to_group("player_corpse")
	add_to_group(InteractArbiter.GROUP)
	# Detection shape (built at runtime so this needs no .tscn).
	# This node sits ON the floor line (the dead character's feet). Lift the detection circle so
	# it overlaps the standing player's body (their capsule spans ~62px up from the floor).
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 30.0
	cs.shape = shape
	cs.position = Vector2(0, -20)
	add_child(cs)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	player = get_tree().get_first_node_in_group("player")
	if corpse_key != "" and WorldState.player_remains.has(corpse_key) and not WorldState.player_corpses.has(corpse_key):
		_spend()
		return
	# A soft, mournful blue glow so the body reads as findable in the dark (distinct from the
	# gold loot orbs — this is someone you lost, not a pickup).
	_light = PointLight2D.new()
	_light.texture = FL.light_texture()
	_light.color = Color(0.6, 0.72, 1.0)
	_light.energy = 0.0
	_light.texture_scale = 0.06
	_light.z_index = 0
	_light.position = Vector2(0, -8)
	add_child(_light)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not spent:
		player = body
		player_nearby = true
		HUD.show_world_prompt(self, "Fallen survivor   [{take}] Recover", global_position)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		HUD.hide_world_prompt(self)


func _input(event: InputEvent) -> void:
	if not player_nearby:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if HUD.pointer_over_widget(event.position) or InteractArbiter.click_waits(self):
			return                          # a HUD widget's click (owner round 45), never a pickup's
		if _is_mouse_over_body():
			var vp := get_viewport()
			_recover()
			vp.set_input_as_handled()      # the click was the body's — no door / stairwell behind it acts too


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if spent:
		return
	if corpse_key != "" and not WorldState.player_corpses.has(corpse_key):
		_spend()                                  # searched down to nothing on the rings
		return
	if _light != null:
		var lvl := _glow_level()
		_light.energy = lvl * 0.5 * (1.0 + 0.08 * sin(_t * 2.4))
		_light.texture_scale = 0.04 + 0.03 * lvl
	if not player_nearby:
		return
	if InteractArbiter.take_pressed(self):
		_recover()


## Where the body's reach overlaps something else that answers [interact] — the merchant's lift, the powered lift, a door, a loose drop, a
## corridor body, the floor-30 backpack, the lobby door, a survivor's [Talk], a scavenge node — the NEAREST answers and exactly one does; the
## body wins a tie (`InteractArbiter`, round 49n). The name is what the tests use.
func _other_is_nearer() -> bool:
	return InteractArbiter.beaten(self)


## An [interact] member (InteractArbiter): the body, the player at it.
func interact_ready() -> bool:
	return player_nearby


func interact_searches() -> bool:
	return true


func interact_x() -> float:
	return global_position.x


func interact_rank() -> int:
	return InteractArbiter.RANK_BODY


func _glow_level() -> float:
	if player == null or spent or not is_instance_valid(player):
		return 0.0
	var dist := global_position.distance_to(player.global_position)
	if dist > GLOW_RANGE:
		return 0.0
	return 1.0 - clampf((dist - PICKUP_RANGE) / (GLOW_RANGE - PICKUP_RANGE), 0.0, 1.0)


func _is_mouse_over_body() -> bool:
	var p = get_tree().get_first_node_in_group("player")
	if p == null:
		return false
	var cam = p.get_node_or_null("Camera2D")
	if cam == null:
		return false
	var mouse_world = cam.get_screen_center_position() + \
		(get_viewport().get_mouse_position() - get_viewport().get_visible_rect().size / 2) / cam.zoom
	return global_position.distance_to(mouse_world) <= PICKUP_RANGE


func _recover() -> void:
	# A body with things on it is SEARCHED on the two rings (the player kneels; the body's ring beside their own pack: take, or lay things down - scripts/body_ring.gd, owner
	# round 48i). What takes no slot comes at once. No pack to open (pockets only), a pad in use, or something else already open: the old "take everything that fits".
	if HUD.body_ring != null and HUD.body_ring.key == corpse_key:
		return                                    # already searching this body (interact again is not "take it all")
	if not WorldState.body_items(corpse_key).is_empty() and HUD.body_ring != null and HUD.body_ring.begin(corpse_key):
		var vals: Dictionary = WorldState.loot_body_valuables(corpse_key)
		_remember_them()
		var bits: Array = []
		if int(vals.get("notes", 0)) > 0:
			bits.append("%d notes" % int(vals["notes"]))
		if int(vals.get("scrap", 0)) > 0:
			bits.append("%d scrap" % int(vals["scrap"]))
		if not bits.is_empty():
			HUD.show_feedback("Recovered " + " and ".join(bits) + ".")
		return
	var summary = WorldState.recover_player_corpse(corpse_key)
	_remember_them()
	var parts: Array = []
	if int(summary.get("notes", 0)) > 0:
		parts.append("%d notes" % int(summary["notes"]))
	if int(summary.get("items_taken", 0)) > 0:
		parts.append("%d item%s" % [int(summary["items_taken"]), "" if summary["items_taken"] == 1 else "s"])
	var left_behind: bool = int(summary.get("items_left", 0)) > 0 or int(summary.get("notes_left", 0)) > 0
	if parts.is_empty():
		HUD.show_feedback("Your pockets are full — make room to take what they carried.", true)
	elif left_behind:
		HUD.show_feedback("Recovered " + " and ".join(parts) + ". Some is still on them — make room.")
	else:
		HUD.show_feedback("Recovered " + " and ".join(parts) + ".")
	if not left_behind:
		_spend()


## Nothing left on them: no prompt, no glow, nothing to press. They lie there still.
func _spend() -> void:
	spent = true
	player_nearby = false
	HUD.hide_world_prompt(self)
	remove_from_group(InteractArbiter.GROUP)
	if _light != null:
		_light.queue_free()
		_light = null
	queue_redraw()


## Collect the fallen character's MEMORY too (STORE_DESIGN corpse recovery + cross-run memory): unlock their lore in the chronicle and leave this character's comment on finding them.
func _remember_them() -> void:
	if corpse_key.is_valid_int():
		var dead_run := int(corpse_key)
		WorldState.recover_run_memory(dead_run, WorldState.make_finder_thought(dead_run))


func _exit_tree() -> void:
	if player_nearby:
		HUD.hide_world_prompt(self)


## The picture of this body when there is one: the last frame of their own death clip (owner 2026-12-07: "dead on floor" - the clip ends on exactly that picture; Joe's alone until round 61, all four's now); null for nobody the
## game knows, and when their drawings or the clips are switched off (`PlayerRig.drawn`, `PlayerRig.joe_clips`): the placeholder is drawn.
func body_texture() -> Texture2D:
	var key := PlayerRig.key_for(character)
	if not PlayerRig.joe_clips or not PlayerRig.drawn(key):
		return null
	return HandDrawnOverlay.clip_frame("death", -1, key)


## Where that picture is drawn, in this node's own space: the cell's bottom edge ON the floor line (the lowest row of the body is the cell's last row, so it lies on the floor - never floating, never sunk), the hips on x 0.
## The SAME rect for a fall facing either way: a fall facing left is that picture MIRRORED about x = 0 (`_draw`). (It is not a negative-width rect: the engine keeps such a rect's left edge where it is and flips the picture, so
## it landed one whole cell to the right of the body - seen in an engine capture, not in the numbers.)
func body_rect() -> Rect2:
	var c := float(HandDrawnOverlay.CELL)
	return Rect2(-c * 0.5, -c, c, c)


## The weapons they still have, on their back and at their hip, as they wore them alive (round 72; the owner: "find the body and even the weapon still on the body, then once they take it it is now on the next character").
func _draw_worn(tint: Color) -> void:
	drawn_worn.clear()
	var row = HandDrawnOverlay.worn_row(PlayerRig.key_for(character), "clip_death.png", -1)
	var on: Dictionary = WorldState.body_worn(corpse_key)
	if row == null:
		return
	for place in on:
		var region = HandDrawnOverlay.worn_region(on[place], place, row)
		if region == null:
			continue
		var size: Vector2 = region.size * HandDrawnOverlay.HELD_SCALE
		var c := float(HandDrawnOverlay.CELL)
		draw_texture_rect_region(STOWED, Rect2(HandDrawnOverlay.worn_at(on[place], place, row) - Vector2(c * 0.5, c) - size * 0.5, size), region, tint)
		drawn_worn.append([on[place], place])


func _draw() -> void:
	if _body_tex != null:
		var near := _glow_level()
		drawn_rect = body_rect()
		drawn_mirrored = face_left
		if drawn_mirrored:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))                # the clip lies head to the right: a fall facing left is the mirror image, about the hips (x = 0)
		draw_texture_rect(_body_tex, drawn_rect, false, Color(1.0 + 0.12 * near, 1.0 + 0.12 * near, 1.0 + 0.22 * near))      # (a little brighter, a little bluer, when the player is near)
		_draw_worn(Color(1.0 + 0.12 * near, 1.0 + 0.12 * near, 1.0 + 0.22 * near))
		if drawn_mirrored:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	drawn_worn.clear()
	drawn_rect = Rect2()
	drawn_mirrored = false
	# A slumped placeholder body (art pass later): a dark torso + head LYING ON the floor line
	# (local y = 0 is the floor, so everything is drawn at y <= 0 — never floating, never sunk),
	# brightening a little when the player is near so it reads as reachable.
	var lvl := _glow_level()
	var body_col := Color(0.24, 0.22, 0.26).lerp(Color(0.42, 0.40, 0.48), lvl)
	var torso := Rect2(-18.0, -12.0, 36.0, 12.0)     # bottom edge on the floor
	draw_rect(torso, body_col)
	draw_circle(Vector2(-24.0, -6.0), 6.0, body_col)  # head resting on the floor
	if lvl > 0.0:
		draw_rect(torso, Color(0.7, 0.8, 1.0, 0.25 * lvl), false, 2.0)
