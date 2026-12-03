extends Node

# THE FOUR PLAYERS' SPRITES (owner 2026-11-14: "start on the core set"; scripts/player_rig.gd, tools/art/player_rigs.py).
#   • every animation NAME the player script plays exists on each character's sprite (a missing one would print an error and freeze a pose);
#   • each keeps the DURATION (frames / speed) the old template sprite had — the script's timers and waits agree;
#   • the cell's bottom edge is on the floor 1 px over the collision feet, and the body's hips on the cell's centre column (flip_h turns it about the body);
#   • the swing is the weapon's own (knife / sword / bat), death does not loop, and a character with no art keeps the old sprite untouched;
#   • the swing's weapon IS in the hand: a swing frame differs from the idle frame by more than an arm's worth of pixels.
# Run: godot --headless res://tests/player_rig_test.tscn

var failures: int = 0
const PLAYED := ["idle", "walk", "run", "crouch_idle", "crouch_walk", "death", "hurt", "punch_jab", "push", "katana_attack_continuous", "sword_attack", "sword_stab",
	"katana_idle", "sword_idle", "katana_walk", "katana_run", "sword_run", "grab", "roll", "air_spin", "gun_idle", "gun_walk", "gun_run", "gun_shoot", "run_aim", "run_shooting", "hide_inside", "hide_in", "hide_behind", "hide_flat", "hide_dark"]
const OLD_DURATION := {"idle": 1.25, "death": 1.4286, "hurt": 0.5, "punch_jab": 1.0, "katana_attack_continuous": 1.0, "gun_shoot": 0.625}


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	PlayerRig.use_character_art = true                       # this suite is about the PROCEDURAL rigs, which are switched off in the game (owner 2026-12-03); the template + hand-drawn overlay is tests/hand_drawn_joe_test.gd
	PlayerRig.hand_drawn_joe = false
	print("=== player rig test ===")
	var old_frames: SpriteFrames = (load("res://scenes/player.tscn").instantiate() as Node).get_node("AnimatedSprite2D").sprite_frames
	for character in ["blond_man", "blond_woman", "bald_man", "dark_woman"]:
		var key: String = PlayerRig.key_for(character)
		check(key != "", "%s has art (%s)" % [character, key])
		var player = load("res://scenes/player.tscn").instantiate()
		var spr: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
		check(PlayerRig.apply(player, spr, character), "%s: the sprite is swapped" % character)
		var frames: SpriteFrames = spr.sprite_frames
		var missing: Array = []
		for a in PLAYED:
			if not frames.has_animation(a):
				missing.append(a)
		check(missing.is_empty(), "%s: every animation the game plays is there (%s missing)" % [character, str(missing)])
		var dur_ok := true
		var why := ""
		for a in OLD_DURATION:
			var d: float = float(frames.get_frame_count(a)) / maxf(0.01, frames.get_animation_speed(a))
			if absf(d - float(OLD_DURATION[a])) > 0.08:
				dur_ok = false
				why += " %s %.2f vs %.2f" % [a, d, float(OLD_DURATION[a])]
		check(dur_ok, "%s: the old durations are kept (%s)" % [character, why.strip_edges()])
		# the walk, run and crouch-walk have their OWN cycle (feet that do not slide: tools/art/player_rigs.py GAITS), written to players.json with the ground speed the feet are right for
		var gait_ok := true
		var gwhy := ""
		for a in ["walk", "run", "crouch_walk", "gun_walk", "gun_run", "katana_walk", "sword_run"]:
			var want_speed: float = PlayerRig.design_speed(a)
			var cyc: float = float(frames.get_frame_count(a)) / maxf(0.01, frames.get_animation_speed(a))
			if want_speed <= 0.0 or cyc < 0.15 or cyc > 0.45:
				gait_ok = false
				gwhy += " %s speed %.0f cycle %.2f" % [a, want_speed, cyc]
		check(gait_ok, "%s: every gait has a design speed and a quick, sensible cycle (%s)" % [character, gwhy.strip_edges()])
		# the weapon HELD has its own idle / walk / run (the old shared ones were empty-handed), and the player script asks for them by weapon type
		var hold_ok := true
		for t in ["bat", "sword", "knife"]:
			for st in ["idle", "walk", "run"]:
				hold_ok = hold_ok and frames.has_animation("hold_%s_%s" % [t, st]) and PlayerRig.hold_anim(spr, t, st) == "hold_%s_%s" % [t, st]
		check(hold_ok, "%s: every melee weapon has its own held idle / walk / run" % character)
		# the pack kneel (scrubbed) + rummage, the reach into a shelf, the ear-cupping listen, and the stairs each have their own strips
		var own_ok := true
		var own_why := ""
		for nm in ["pack_kneel", "pack_open", "grab", "listen", "stairs_up", "stairs_down"]:
			if not frames.has_animation(nm) or frames.get_frame_count(nm) < 4:
				own_ok = false
				own_why += " " + nm
		check(own_ok, "%s: the pack, grab, listen and stairs animations exist (%s missing)" % [character, own_why.strip_edges()])
		check(PlayerRig.stairs_anim(spr, "up") == "stairs_up" and PlayerRig.stairs_anim(spr, "down") == "stairs_down", "%s: the stair pan asks for the climb / descent strips" % character)
		check(not frames.get_animation_loop("pack_kneel") and frames.get_animation_loop("pack_open"), "%s: the kneel is a one-way scrub, the open pack loops" % character)
		# the torch held out and the overhand throw have their own strips, and the player script asks for them
		var torch_ok := true
		for st in ["idle", "walk", "run"]:
			torch_ok = torch_ok and frames.has_animation("torch_%s" % st) and PlayerRig.torch_anim(spr, st) == "torch_%s" % st
		check(torch_ok, "%s: the torch has its own held idle / walk / run" % character)
		check(frames.has_animation("throw") and PlayerRig.throw_anim(spr) == "throw" and not frames.get_animation_loop("throw"), "%s: the throw has its own strip and does not loop" % character)
		var throw_s: float = float(frames.get_frame_count("throw")) / maxf(0.01, frames.get_animation_speed("throw"))
		check(absf(throw_s - 0.5) < 0.05, "%s: the throw takes the half second the script allows (%.2f s)" % [character, throw_s])
		check(PlayerRig.hold_anim(spr, "gun", "idle") == "katana_idle", "%s: an unknown weapon type falls back to the old shared one" % character)
		check(PlayerRig.design_speed("walk") > 100.0 and PlayerRig.design_speed("run") > PlayerRig.design_speed("walk") and PlayerRig.design_speed("crouch_walk") < PlayerRig.design_speed("walk"), "%s: the run is faster than the walk, the crouch-walk slower" % character)
		check(not frames.get_animation_loop("death") and not frames.get_animation_loop("gun_shoot"), "%s: death and the shot do not loop" % character)
		check(frames.get_frame_count("gun_walk") == 8 and frames.get_frame_count("gun_shoot") == 10, "%s: the gun animations keep their frame counts the tests pin" % character)
		var cell_h: float = float(frames.get_frame_texture("idle", 0).get_height())
		var feet: float = spr.position.y + cell_h * 0.5
		check(is_equal_approx(feet, EnemyFeetRef.collision_bottom(player) - 1.0), "%s: the cell's bottom edge is 1 px over the collision feet (%.1f)" % [character, feet])
		check(PlayerRig.swing_anim(spr, "knife") == "swing_knife" and PlayerRig.swing_anim(spr, "sword") == "swing_sword" and PlayerRig.swing_anim(spr, "bat") == "swing_bat"
			and PlayerRig.swing_anim(spr, "") == "katana_attack_continuous", "%s: each weapon swings its own swing" % character)
		# the weapon is in the hand: a swing frame is not the idle frame
		var idle_img: Image = frames.get_frame_texture("idle", 0).get_image()
		var big := 0
		for a in ["swing_bat", "swing_sword", "swing_knife"]:
			var mid: Image = frames.get_frame_texture(a, frames.get_frame_count(a) / 2).get_image()
			var diff := 0
			for y in range(0, idle_img.get_height(), 2):
				for x in range(0, idle_img.get_width(), 2):
					if idle_img.get_pixel(x, y).a != mid.get_pixel(x, y).a:
						diff += 1
			if diff > 120:
				big += 1
		check(big == 3, "%s: all three swings draw the weapon and the arm (%d of 3 differ from the idle)" % [character, big])
		player.free()
	# a character with no art keeps the old template sprite
	var p2 = load("res://scenes/player.tscn").instantiate()
	var s2: AnimatedSprite2D = p2.get_node("AnimatedSprite2D")
	var before: SpriteFrames = s2.sprite_frames
	check(not PlayerRig.apply(p2, s2, "nobody") and s2.sprite_frames == before and is_equal_approx(s2.scale.x, 2.0), "an unknown character leaves the old sprite alone")
	p2.free()
	print("=== %s (%d failures) ===" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


const EnemyFeetRef := preload("res://scripts/enemy_feet.gd")
