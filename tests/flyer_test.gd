extends Node

# THE FLYER (docs/ENEMY_MOVEMENT.md; scripts/enemy_zombie_flyer.gd): a thing that hangs at head height and bobs.
#   • it is a zombie-group enemy AND a flyer, fragile, with its sprite lifted off the floor by its height while the collision box stays put;
#   • a swing reaches it only on the low half of its bob; a dead one can always be hit; a bite finds a crouching player only when it dives;
#   • the corridor spawner can pick it (WorldState.enemy_type_for) and maps it to its scene; the player's swing asks `can_be_meleed`.
# Run: godot --headless res://tests/flyer_test.tscn

const EnemyFeet := preload("res://scripts/enemy_feet.gd")

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


const DARK := 110.0 / 255.0         # a pixel whose brightest channel is below this is BODY (the Seam's mass is near-black); brighter is LIGHT (the rift, its rays, its rings)


## What the player SEES of one frame: its opaque pixels x the sprite's global scale.
func _seen_size(spr: AnimatedSprite2D, anim: String, frame: int) -> Vector2:
	var used: Rect2i = spr.sprite_frames.get_frame_texture(anim, frame).get_image().get_used_rect()
	var sc: Vector2 = spr.get_global_transform().get_scale()
	return Vector2(float(used.size.x) * absf(sc.x), float(used.size.y) * absf(sc.y))


## What the player sees of the Seam's MASS in one frame: the width and height of its dark pixels only (the light it throws about does not count as size), x the sprite's global scale.
func _mass_size(spr: AnimatedSprite2D, anim: String, frame: int) -> Vector2:
	var img: Image = spr.sprite_frames.get_frame_texture(anim, frame).get_image()
	var lo := Vector2i(img.get_width(), img.get_height())
	var hi := Vector2i(-1, -1)
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and maxf(c.r, maxf(c.g, c.b)) < DARK:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Vector2.ZERO
	var sc: Vector2 = spr.get_global_transform().get_scale()
	return Vector2(float(hi.x - lo.x + 1) * absf(sc.x), float(hi.y - lo.y + 1) * absf(sc.y))


func _ready() -> void:
	print("=== flyer test ===")
	var host := Node2D.new()
	add_child(host)
	var f = load("res://scenes/enemy_zombie_flyer.tscn").instantiate()
	f.hp_floor = 2                                   # (the deep floors have 1 hp for everything: look at a floor where a standard has plenty)
	host.add_child(f)
	await get_tree().process_frame
	var std = load("res://scenes/enemy_zombie_standard.tscn").instantiate()
	std.hp_floor = 2
	host.add_child(std)
	await get_tree().process_frame
	check(f.is_in_group("flyer") and f.is_in_group("zombie") and not f.is_in_group("crawler"), "it is a flyer and a zombie-group enemy, not a crawler")
	check(f.max_hp < std.max_hp, "fragile: %d hp against a standard's %d" % [f.max_hp, std.max_hp])
	# THE FLYER STAYS SMALL (owner 2026-12-03, playtest: "the flying enemy is crazy big. I think reduce the size by half... it really dominated the screen"; kept through the Seam redraw, round 50u). What the player SEES
	# of its MASS (the dark pixels of its Idle frame, and of the widest frame of its shriek, x the sprite's global scale) against a standing zombie's height: the old ball was 74 / 87 px wide against the zombie's 84 tall;
	# the Seam's mass is ~29 / ~37. The LIGHT it throws about (rays and rings at the shriek) is not mass, but it is held too: it may not take the screen either.
	var fspr: AnimatedSprite2D = f.get_node("AnimatedSprite2D")
	var idle_mass: Vector2 = _mass_size(fspr, "Idle", 0)
	var scream_mass: Vector2 = _mass_size(fspr, "Attack", 4)
	var idle_seen: Vector2 = _seen_size(fspr, "Idle", 0)
	var scream_seen: Vector2 = _seen_size(fspr, "Attack", 4)
	var zombie_seen: Vector2 = _seen_size(std.get_node("AnimatedSprite2D"), "Idle", 0)
	check(idle_mass.x > 0.0 and idle_mass.x <= zombie_seen.y * 0.55 and scream_mass.x <= zombie_seen.y * 0.65,
		"the Seam's mass is %.0f px wide (%.0f shrieking) against a standing zombie's %.0f tall: at most 55 %% (65 %% shrieking)" % [idle_mass.x, scream_mass.x, zombie_seen.y])
	check(idle_seen.x <= zombie_seen.y * 0.55 and scream_seen.x <= zombie_seen.y * 1.25 and scream_seen.y <= zombie_seen.y,
		"…and with its light it is %.0f px wide (%.0f x %.0f shrieking): never wider than 125 %% of that zombie, never taller" % [idle_seen.x, scream_seen.x, scream_seen.y])
	# …and it still hovers on the same footing: lying on the floor its lowest drawn row is on the player's line (the lift measures it, whatever the cell size), so the hover's height is the air under it
	var cbox: CollisionShape2D = f.get_node("CollisionShape2D")
	var at_rest: float = EnemyFeet.drawn_bottom(fspr) + f.height()
	var line: float = EnemyFeet.collision_bottom(f) - EnemyFeet.PLAYER_DRAWN_ABOVE_COLLISION
	check(absf(at_rest - line) < 0.6 and cbox != null, "on the floor its drawn feet are on the player's row (%.1f vs %.1f)" % [at_rest, line])
	# …and what stops a player and takes a bite is the MASS, not the light thrown about it: the box is about as wide as the dark body (it was a 56 px box round a 74 px ball; the Seam's mass is ~29 px)
	var box := cbox.shape as RectangleShape2D if cbox != null else null
	check(box != null and box.size.x >= idle_mass.x and box.size.x <= idle_mass.x + 16.0,
		"its collision box is %.0f px wide: its mass (%.0f px) and a little, not its light (%.0f px with the rays)" % [box.size.x if box != null else -1.0, idle_mass.x, idle_seen.x])
	var cs: CollisionShape2D = f.get_node("CollisionShape2D")
	var shape_y: float = cs.position.y
	f._twitch = Vector2.ZERO
	f._phase = Vector2.ZERO
	f._t = PI / 2.0 / f.HOVER_RATE
	f._h = f.target_height()
	f._apply_height()
	check(absf(f.height() - (f.HOVER_BASE + f.HOVER_AMP)) < 0.01, "the top of the bob is %.0f px up" % f.height())
	check(not f.can_be_meleed(), "up high a swing goes under it")
	var spr: AnimatedSprite2D = f.get_node("AnimatedSprite2D")
	check(absf(spr.position.y - (f._sprite_p0.y - f.height())) < 0.01, "its sprite is lifted by its height")
	check(cs.position.y == shape_y, "the collision box stays on the floor (every feet measurement reads it)")
	f._t = -PI / 2.0 / f.HOVER_RATE
	f._h = f.target_height()
	check(f.can_be_meleed(), "down low (%.0f px) a swing reaches it" % f.height())
	# the bite: a stub player
	var src := GDScript.new()
	src.source_code = "extends Node2D\nvar is_crouching = false\nvar hits = 0\nfunc receive_hit(n):\n\thits += n\n"
	check(src.reload() == OK, "the stub player compiles")
	var pl := Node2D.new()
	pl.set_script(src)
	host.add_child(pl)
	f.player = pl
	f._h = 56.0
	f._deliver_attack(0.0)
	check(pl.hits == 1, "a STANDING player is bitten however high it is")
	pl.is_crouching = true
	f._deliver_attack(0.0)
	check(pl.hits == 1, "a CROUCHING player is passed over while it is high")
	f._h = 24.0
	f._deliver_attack(0.0)
	check(pl.hits == 2, "...and bitten when it dives")
	# the dive: shriek, then the lunge (held wide open on the strike frame — it no longer spins), then a bite where it lands, then a cooldown
	pl.is_crouching = false
	pl.global_position = f.global_position + Vector2(150.0, 0.0)
	f._dive_cd = 0.0
	check(f._ai_override(150.0, 150.0, 220.0) and f.dive == "scream", "inside DIVE_RANGE it stops and SHRIEKS first (the tell)")
	check(spr.animation == "Attack", "...with its rift opening (the Attack frames)")
	f._dive_t = 0.0
	check(f._ai_override(150.0, 150.0, 220.0) and f.dive == "spin", "...then lunges at the player")
	check(spr.animation == "Attack" and spr.frame == f.STRIKE_FRAME and not spr.is_playing(), "...held wide open on the strike frame (frame %d, paused)" % spr.frame)
	check(spr.rotation == 0.0, "...without turning over (it does not spin any more)")
	var hits0: int = pl.hits
	f._dive_t = 0.5
	f._ai_override(10.0, 10.0, 220.0)
	check(f.dive == "" and pl.hits == hits0 + 1 and spr.rotation == 0.0 and f._dive_cd > 1.0, "...bites where it lands, and cools down")
	check(spr.animation == "Attack" and spr.frame == f.STRIKE_FRAME and spr.is_playing(), "...and the rift closes on from the strike frame (the Attack plays on, it does not restart)")
	f._dive_cd = 0.0
	f.hurt_timer = 0.5
	check(not f._ai_override(150.0, 150.0, 220.0) and f.dive == "", "a hurt one does not dive")
	f.hurt_timer = 0.0
	f.is_dead = true
	check(f.can_be_meleed() and f.target_height() == 0.0, "a dead one is on the floor and can be hit")
	# the spawner
	var seen_fly := false
	var seen_crawl := false
	WorldState.current_run = 1
	for i in range(700):
		var t: String = WorldState.enemy_type_for(10, "10:%d:388" % (150 + i * 3))
		seen_fly = seen_fly or t == "zombie_flyer"
		seen_crawl = seen_crawl or t == "zombie_crawler"
	check(seen_fly and seen_crawl, "the corridor mix still lays blobs and now lays flyers (flyer %s, blob %s)" % [str(seen_fly), str(seen_crawl)])
	var bf_src := FileAccess.get_file_as_string("res://scripts/building_floors.gd")
	check(bf_src.contains('"zombie_flyer": preload("res://scenes/enemy_zombie_flyer.tscn")') and bf_src.contains('"zombie_flyer": 374.0'), "building_floors maps the flyer to its scene and its settled origin")
	var pl_src := FileAccess.get_file_as_string("res://scripts/player.gd")
	check(pl_src.contains("can_be_meleed"), "the player's swing asks an enemy whether it can be reached")
	host.queue_free()
	await get_tree().process_frame
	print("=== %s ===" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
