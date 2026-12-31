extends Node

# DEV TOOL - THE SOUND REEL: every recorded sound of the creatures and the fire (docs/AUDIO.md "The recorded sounds"), one after another, in a real corridor, with its name on the screen. A suite can only check that a
# sound is PLAYED; whether it is any good is for a person's ear, and this is the quickest way through all of them.
#   In the editor: open tools/sound_reel.tscn and press F6. SPACE skips to the next, R plays this one again.
#   As a video:    xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 24 --write-movie <file>.avi res://tools/sound_reel.tscn -- --only=standard,big      (then ffmpeg to mp4)
# `--only=` picks chapters: standard overgrown rotten crawler_rotten big crawler crawler_half flyer longarm spitter bulb blow fire fight.  The number under a name is the file's (assets/audio/creatures/<kind>_<moment>_<n>.wav).

const NAMES := {"standard": "THE SERVANT", "overgrown": "THE OVERGROWN SERVANT", "rotten": "THE ROT SERVANT", "crawler_rotten": "THE ROT BLOATED", "big": "THE DEEP", "crawler": "THE BLOATED", "crawler_half": "A HALF OF THE BLOATED", "flyer": "THE SEAM", "longarm": "THE CHIMERA",
	"spitter": "THE POD", "bulb": "THE BULB"}
const SAYS := {"idle": "about its business", "spot": "it has seen you", "wake": "it tears itself loose", "drop": "it lets go of the wall", "strike": "it strikes", "shriek": "the shriek before it dives",
	"spit": "it spits", "lash_red": "the low lash", "lash_white": "the high lash", "splat": "what it threw lands", "burst": "it bursts", "born": "it is thrown out of the puddle", "hurt": "hurt", "death": "it dies",
	"slash": "the air tears where it died", "slash_loop": "the slash, while it stands"}
const ORDER := ["idle", "spot", "wake", "drop", "born", "shriek", "strike", "spit", "lash_red", "lash_white", "burst", "splat", "hurt", "death", "slash", "slash_loop"]
const POSE := {"strike": "Attack", "shriek": "Attack", "spit": "Attack", "lash_red": "Attack", "lash_white": "Attack", "burst": "Attack", "hurt": "Hit", "death": "Death", "spot": "Walk"}
const MOUTHS := ["idle", "spot", "wake", "drop", "born", "shriek", "strike", "hurt", "death"]          # said with its mouth: at the kind's own level (the rest are sounds at a spot, at 0 dB)
const GAP := 0.45
const PX := 560.0

var _bf: Node = null
var _p: Node2D = null
var _title: Label = null
var _line: Label = null
var _skip := false
var _again := false


func _ready() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	_labels()
	await get_tree().process_frame
	await _corridor()
	AudioServer.set_bus_mute(AudioServer.get_bus_index(Game.MUSIC_BUS), true)
	for kind in NAMES:
		if only.is_empty() or kind in only:
			await _creature(kind)
	if only.is_empty() or "blow" in only:
		await _blows()
	if only.is_empty() or "fire" in only:
		await _fires()
	if only.is_empty() or "fight" in only:
		await _fight()
	_say("", "")
	_bf.free()
	for i in 12:                                     # (what was still sounding lets go of its recording before the game closes)
		await get_tree().process_frame
	get_tree().quit()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		_skip = _skip or e.keycode == KEY_SPACE
		_again = _again or e.keycode == KEY_R


func _labels() -> void:
	var c := CanvasLayer.new()
	c.layer = 90
	add_child(c)
	var font: Font = load("res://assets/fonts/PixelOperator8-Bold.ttf")
	for i in 2:
		var l := Label.new()
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 32 if i == 0 else 24)
		l.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80) if i == 0 else Color(0.80, 0.76, 0.68))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 10)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, 40 if i == 0 else 88)
		l.size = Vector2(1152, 40)
		c.add_child(l)
		if i == 0:
			_title = l
		else:
			_line = l


func _say(title: String, line: String) -> void:
	_title.text = title
	_line.text = line


func _wait(t: float) -> void:
	_skip = false
	while t > 0.0 and not _skip and not _again:
		await get_tree().process_frame
		t -= get_process_delta_time()


func _corridor() -> void:
	WorldState.new_game()
	WorldState.is_first_run = false
	WorldState.tutorial_completed = true
	WorldState.god_mode = true
	WorldState.current_run = 1
	WorldState.current_floor = 12
	WorldState.dev_hazard_mode = 0
	while WorldState.fire_intensity(12) >= 0 or WorldState.current_character() != "blond_man":          # (a floor with no fire of its own, and Joe on it: the only one with his own art so far)
		WorldState.master_seed += 1
	for n in [12, 13]:
		WorldState.clear_stair_block(n)
	_bf = load("res://scenes/building_floors.tscn").instantiate()
	add_child(_bf)
	for i in 3:
		await get_tree().physics_frame
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("survivor"):
		z.free()
	_p = _bf.get_node("Player")
	_p.global_position = Vector2(PX, 386.0)
	HUD.visible = false
	await _wait(0.6)


func _put(kind: String, dx: float = 95.0) -> Node:
	var z = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(PX + dx, 370.0 if kind in ["standard", "overgrown", "rotten"] else 374.0)
	_bf.add_child(z)
	return z


## One kind: each of its moments, each of its recordings for it, in the pose it is heard in.
func _creature(kind: String) -> void:
	var row: Dictionary = EnemyVoice.KINDS[kind]
	_say(NAMES[kind], "")
	var z = _put(kind)
	await _wait(0.3)
	z.set_physics_process(false)
	z.animated_sprite.flip_h = z.animated_sprite.flip_h
	for moment in ORDER:
		var pool := EnemyVoice.streams(kind, moment)
		for i in pool.size():
			while true:
				_again = false
				_say(NAMES[kind], "%s   %s" % [SAYS[moment], str(pool[i].resource_path.get_file().trim_suffix(".wav")).trim_prefix(kind + "_")])
				var sp: AnimatedSprite2D = z.animated_sprite
				var pose: String = POSE.get(moment, "Idle")
				if sp.sprite_frames.has_animation(pose):
					sp.speed_scale = 1.0
					sp.stop()
					sp.play(pose)
				var st: AudioStream = pool[i]
				var secs := st.get_length()
				var pl
				if moment == "slash_loop":
					pl = Sfx.at(_bf, Sfx.looped(st), z.global_position, 0.0, 1.0, 700.0, Game.ENEMY_BUS)
					secs = 3.0
				elif moment in MOUTHS:
					pl = z.moan_player
					pl.stream = st
					pl.pitch_scale = 1.0
					pl.volume_db = float(row["db"]) + float(EnemyVoice.LOUDER.get(moment, 0.0))
					pl.play()
				else:
					pl = Sfx.at(_bf, st, z.global_position, 0.0, 1.0, 700.0, Game.ENEMY_BUS)
				await _wait(secs + GAP)
				if is_instance_valid(pl):
					pl.stop()
					if pl != z.moan_player:
						pl.queue_free()
				if not _again:
					break
	z.free()


func _blows() -> void:
	var all: Array = EnemyVoice.BLOWS + EnemyVoice.BLOW_HEAVY
	for i in all.size():
		_say("A BLOW THAT LANDS ON YOU", "%s   %s" % ["a light one" if i < 3 else "a heavy one", all[i].resource_path.get_file().trim_suffix(".wav")])
		_p.flash_hurt()
		Sfx.at(_bf, all[i], _p.global_position, EnemyVoice.BLOW_DB, 1.0, EnemyVoice.BLOW_REACH, Game.ENEMY_BUS)
		await _wait(all[i].get_length() + GAP)


func _fires() -> void:
	for stage in [0, 1]:
		var ff = load("res://scripts/fire_field.gd").new()
		ff.floor_num = 12
		ff.stage = stage
		_bf.add_child(ff)
		ff.ignite_span(PX + 70.0, PX + 260.0)
		_say("FIRE", ["a light fire in a corridor, beside it", "a blaze, beside it"][stage])
		await _wait(5.0)
		ff.free()
	var shots := [["a Molotov in the air", [load("res://assets/audio/fire/molotov_whoosh_0.wav"), load("res://assets/audio/fire/molotov_whoosh_1.wav"), load("res://assets/audio/fire/molotov_whoosh_2.wav")], 1.5],
		["it goes up", FireSound.IGNITE, FireSound.IGNITE_DB], ["a body catches light", FireSound.CATCH, FireSound.CATCH_DB], ["the extinguisher", FireSound.JET, FireSound.JET_DB], ["it lands on the flames", FireSound.DOUSE, FireSound.DOUSE_DB]]
	for row in shots:
		for i in row[1].size():
			_say("FIRE", "%s   %d" % [row[0], i + 1])
			Sfx.at(_bf, row[1][i], _p.global_position + Vector2(60, 0), float(row[2]))
			await _wait(row[1][i].get_length() + GAP)


## The mix: three Servants and a Deep at a player who stands there, with the music on.
func _fight() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(Game.MUSIC_BUS), false)
	_say("ALL TOGETHER", "three Servants and the Deep, with the music")
	var them := []
	for row in [["standard", 170.0], ["standard", 230.0], ["standard", -210.0], ["big", 300.0]]:
		them.append(_put(row[0], row[1]))
	for z in them:
		z.max_hp = 60
		z.current_hp = 60
	await _wait(9.0)
	for i in 5:
		for z in them:
			if is_instance_valid(z) and not z.is_dead and absf(z.global_position.x - _p.global_position.x) < 90.0:
				z.receive_damage(1 if i < 3 else 99, "blunt")
				break
		await _wait(1.3)
	await _wait(3.0)
	for z in them:
		if is_instance_valid(z):
			z.free()
