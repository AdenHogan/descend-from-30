extends Node

# THE RECORDED SOUNDS (round 60: scripts/enemy_voice.gd, fire_sound.gd, sfx.gd; cut by tools/cut_recordings.py). A suite cannot hear, so it checks that the right recording is PLAYED at the right moment:
#   * every kind of data/enemy_kinds.json has a set of recordings of its own, none shared with another kind, and no recording lies unused;
#   * live, each kind: its idle sound, "it has seen you", its strike, being hurt, dying - and a blow that lands on you, but not one that a dive roll goes under;
#   * who may cut off whom, and that a crowd is not a choir;
#   * the two that were silent for a year of rounds (a newborn half's squeal, a Bloated letting go of the wall: they played a mouth that had never been given a sound);
#   * fire: a light one crackles, a blaze roars, a burning flat is heard at all, a body goes up with one whoomph, the canister jets and the flames hiss;
#   * a loop goes on after its first pass (the night's rain did not).
# Run: godot --headless res://tests/enemy_voice_test.tscn

const LINE := 370.0

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== enemy voice + fire sound test ===")
	await get_tree().process_frame
	WorldState.new_game()
	WorldState.current_floor = 12
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var parts := {"table": _test_table, "one_door": _test_loops_have_one_door, "kinds": _test_kinds_live, "blows": _test_blows, "rank": _test_who_cuts_off_whom, "crowd": _test_a_crowd,
		"silent_two": _test_the_silent_two, "rooted": _test_rooted, "splats": _test_splats, "loops": _test_fire_loops, "alight": _test_body_alight, "canister": _test_extinguisher,
		"round": _test_loops_go_round}
	for part in parts:
		if only == "" or part in only.split(","):
			await parts[part].call()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


# ------------------------------------------------------------------------------------------------------------------------------------------- helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## A bare floor to stand things on, with a floor under it.
func _bare() -> Node2D:
	var f := Node2D.new()
	var body := StaticBody2D.new()
	body.position = Vector2(0, 449)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(9000, 60)
	cs.shape = r
	body.add_child(cs)
	f.add_child(body)
	add_child(f)
	return f


func _put(parent: Node, kind: String, x: float) -> Node:
	var z: Node = load("res://scenes/enemy_zombie_%s.tscn" % kind).instantiate()
	z.position = Vector2(x, LINE)
	parent.add_child(z)
	return z


func _player(parent: Node, x: float) -> Node2D:
	WorldState.player_health = 0                   # (health is kept between scenes: five tests' blows would kill the sixth's player before it began)
	WorldState.is_dying = false
	var p: Node2D = load("res://scenes/player.tscn").instantiate()
	p.name = "Player"
	p.position = Vector2(x, 386.0)
	parent.add_child(p)
	return p


func _drop(parent: Node) -> void:
	parent.free()
	await get_tree().process_frame


## Is it saying `moment` right now? (its mouth is open, and what comes out is one of that moment's recordings)
func _says(z: Node, moment: String) -> bool:
	return z.moan_player != null and z.moan_player.playing and z.moan_player.stream != null and z.moan_player.stream in EnemyVoice.streams(EnemyVoice.kind_of(z), moment)


## Every sound of its own (AudioStreamPlayer2D) under `at` whose recording is one of `pool`.
func _sounds(at: Node, pool: Array) -> Array:
	var out: Array = []
	for c in at.get_children():
		if c is AudioStreamPlayer2D and c.stream in pool and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _wavs(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".wav.import"):
			out.append(dir + "/" + f.trim_suffix(".import"))
	return out


# ------------------------------------------------------------------------------------------------------------------------------------------- the table

func _test_table() -> void:
	print("[every kind has a set of its own, and no recording lies unused]")
	var owner_of := {}
	var shared: Array = []
	for kind in EnemyTraits.kinds():
		check(EnemyVoice.SOUNDS.has(kind) and EnemyVoice.KINDS.has(kind), "%s has its recordings and its place in the mix" % kind)
		var need: Array = ["idle", "strike"]
		if kind != "crawler_half":
			need.append("hurt")                     # (one blow kills a half: it is never hurt)
		if kind != "flyer":
			need.append("death")                    # (the Seam's death is the slash it leaves)
		var missing := need.filter(func(m): return EnemyVoice.streams(kind, m).is_empty())
		check(missing.is_empty(), "...a sound for %s%s" % [", ".join(PackedStringArray(need)), "" if missing.is_empty() else " - MISSING: %s" % str(missing)])
		for moment in EnemyVoice.SOUNDS.get(kind, {}):
			for st in EnemyVoice.streams(kind, moment):
				if owner_of.has(st.resource_path) and owner_of[st.resource_path] != kind:
					shared.append(st.resource_path.get_file())
				owner_of[st.resource_path] = kind
	check(shared.is_empty(), "no two kinds share a recording%s" % ("" if shared.is_empty() else ": %s" % str(shared)))
	check(EnemyVoice.SOUNDS.size() == EnemyTraits.kinds().size(), "...and there is no row for a kind that does not exist")
	for plant in ["spitter", "bulb"]:
		check(EnemyVoice.streams(plant, "spot").is_empty(), "%s: a plant does not cry out when it sees you" % plant)
		check(float(EnemyVoice.KINDS[plant]["reach"]) < float(EnemyVoice.KINDS["standard"]["reach"]), "...and is heard from nearer than anything with a throat")
	for b in EnemyVoice.BLOWS + EnemyVoice.BLOW_HEAVY:
		owner_of[b.resource_path] = "a blow"
	var unused := _wavs("res://assets/audio/creatures").filter(func(p): return not owner_of.has(p))
	check(unused.is_empty() and owner_of.size() >= 100, "every one of the %d creature recordings is somebody's%s" % [owner_of.size(), "" if unused.is_empty() else " - UNUSED: %s" % str(unused)])
	var text := ""
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			text += FileAccess.get_file_as_string("res://scripts/" + f)
	var mute := _wavs("res://assets/audio/fire").filter(func(p): return not text.contains(p.get_file()))
	check(mute.is_empty(), "every fire recording is played by some script%s" % ("" if mute.is_empty() else " - UNUSED: %s" % str(mute)))
	check(not text.contains("audio/zombie/moan_"), "nothing uses the four synthesised moans any more")


## `AudioStreamWAV.loop_mode` is set in one place (Sfx.looped): a WAV told to loop and not told where it ends stops at once or goes round a fifth of itself, and both shipped.
func _test_loops_have_one_door() -> void:
	print("[a loop is made in one place]")
	var others: Array = []
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd") and f != "sfx.gd" and FileAccess.get_file_as_string("res://scripts/" + f).contains("loop_mode = "):
			others.append(f)
	check(others.is_empty(), "no script sets a WAV's loop itself%s" % ("" if others.is_empty() else ": %s" % str(others)))


# ------------------------------------------------------------------------------------------------------------------------------------------- each kind, live

func _test_kinds_live() -> void:
	for kind in EnemyTraits.kinds():
		print("[%s, live]" % kind)
		# idle: nobody about
		var f := _bare()
		var z = _put(f, kind, 600.0)
		await _frames(2)
		var row: Dictionary = EnemyVoice.KINDS[kind]
		check(z.moan_player != null and z.moan_player.name == "MoanPlayer" and z.moan_player.bus == Game.ENEMY_BUS and z.voice_kind == kind, "it has a mouth, on the enemies' bus, and knows whose voice it has")
		check(z.voice_pitch >= float(row["pitch"][0]) - 0.001 and z.voice_pitch <= float(row["pitch"][1]) + 0.001, "...at its own pitch (%.2f)" % z.voice_pitch)
		if kind == "overgrown":
			z.rooted = false                             # (rooted it is silent: _test_rooted)
		z.moan_timer = 0.0
		await _frames(2)
		check(_says(z, "idle"), "it makes its idle sound when its time comes")
		check(z.moan_timer > 1.0, "...and waits before the next (%.1f s)" % z.moan_timer)
		z.moan_player.stop()
		# it has seen somebody
		if not EnemyVoice.streams(kind, "spot").is_empty():
			var who := Node2D.new()
			f.add_child(who)
			EnemyMind.spotted(z, who)
			check(_says(z, "spot"), "it says so when it has seen you")
			z.moan_player.stop()
		# hurt, then dead
		if kind != "crawler_half":
			z.max_hp = 6                                 # (its health is dealt by the building: a Seam of one point died of the "light" blow in one building in some)
			z.current_hp = 6
			z.receive_damage(1, "blunt")
			check(not z.is_dead and _says(z, "hurt"), "a blow that does not kill it hurts")
			await _frames(1)
		z.receive_damage(999, "blunt")
		check(z.is_dead, "...and one that does kills it")
		if kind == "flyer":
			await _frames(int(z.DEATH_SLASH_DELAY * 60.0) + 14)
			var torn := _sounds(f, EnemyVoice.streams("flyer", "slash"))
			check(torn.size() == 1, "the air tears open with a crack (%d)" % torn.size())
			var slash = z.slash
			check(slash != null and slash._hum != null and slash._hum.playing and slash._hum.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "...and the slash hums while it stands")
			var loud: float = slash._hum.volume_db
			await _frames(20)
			check(slash._hum.volume_db > loud and slash._hum.volume_db < 0.1, "...swelling as its light does (%.0f -> %.0f dB)" % [loud, slash._hum.volume_db])
		else:
			check(_says(z, "death"), "it dies out loud")
		await _drop(f)
		# its strike, at a player who stands there
		var g := _bare()
		var p := _player(g, 600.0)
		p.untouchable = true
		var gap := {"spitter": 200.0, "bulb": 120.0, "longarm": 100.0, "flyer": 40.0}
		var y = _put(g, kind, 600.0 + float(gap.get(kind, 40.0)))
		if kind == "overgrown":
			y.rooted = false
		y.moan_timer = 999.0
		var struck := false
		var opened := false
		for i in 240:
			await get_tree().physics_frame
			if y.state == "attack" or str(y.get("pounce")) == "wind":
				opened = true
				struck = _says(y, "strike")
				break
			if kind == "flyer" and y.dive == "scream":
				opened = true
				struck = _says(y, "shriek")
				break
		check(opened and struck, "it winds up a blow out loud%s" % ("" if opened else " (it never struck)"))
		await _drop(g)


func _test_blows() -> void:
	print("[a blow that lands on you is heard, one a dive roll goes under is not]")
	for kind in ["standard", "big", "crawler", "longarm", "overgrown", "rotten", "crawler_rotten"]:
		var f := _bare()
		var p := _player(f, 600.0)
		var z = _put(f, kind, 640.0)
		await _frames(2)
		var all: Array = EnemyVoice.BLOWS + EnemyVoice.BLOW_HEAVY
		p.is_rolling = true
		_land(z)
		check(_sounds(f, all).is_empty(), "%s: under a roll there is nothing to hear" % kind)
		p.is_rolling = false
		z.state = "chase"
		_land(z)
		var heavy: bool = int(EnemyTraits.value(kind, "attack_damage", -1)) != 1          # (the Deep's 2 is hard-coded: its row says -1)
		var heard := _sounds(f, EnemyVoice.BLOW_HEAVY if heavy else EnemyVoice.BLOWS)
		check(heard.size() == 1 and _sounds(f, all).size() == 1, "%s: %s thud where it lands" % [kind, "a deep" if heavy else "a"])
		check(heard.size() == 1 and heard[0].global_position.distance_to(p.global_position) < 2.0, "...on you")
		await _drop(f)
	# the Chimera's two lashes cut the air whether they land or not
	var g := _bare()
	var q := _player(g, 100.0)
	q.untouchable = true
	var c = _put(g, "longarm", 640.0)
	await _frames(2)
	c._deliver_red(9999.0)
	c._deliver_attack(9999.0)
	check(_sounds(g, EnemyVoice.streams("longarm", "lash_red")).size() == 1 and _sounds(g, EnemyVoice.streams("longarm", "lash_white")).size() == 1, "each of the Chimera's lashes cuts the air")
	await _drop(g)


## The moment its blow lands, whatever kind it is.
func _land(z) -> void:
	if z.is_in_group("big_zombie"):
		z.state = "attack"
		z.state_timer = 0.0
		z._physics_process(0.001)
	else:
		z._deliver_attack(0.0)


func _test_who_cuts_off_whom() -> void:
	print("[a cry of pain cuts off a moan, a moan cuts off nothing]")
	var f := _bare()
	var z = _put(f, "standard", 600.0)
	await _frames(2)
	check(EnemyVoice.say(z, "idle") and _says(z, "idle"), "it moans")
	check(not EnemyVoice.say(z, "idle"), "...and does not start again in the middle of it")
	check(EnemyVoice.say(z, "strike") and _says(z, "strike"), "a strike cuts the moan off")
	check(not EnemyVoice.say(z, "spot") and _says(z, "strike"), "...and seeing you does not cut off the strike")
	check(EnemyVoice.say(z, "hurt") and _says(z, "hurt"), "pain cuts off the strike")
	check(not EnemyVoice.say(z, "strike") and _says(z, "hurt"), "...and the next strike waits for it")
	check(EnemyVoice.say(z, "death") and _says(z, "death"), "death cuts off everything")
	check(not EnemyVoice.say(z, "hurt") and _says(z, "death"), "...and nothing cuts off death")
	check(not EnemyVoice.say(z, "shriek"), "a kind says nothing it has no recording for")
	z.moan_player.stop()
	check(EnemyVoice.say(z, "idle"), "a mouth that has finished may start again with anything")
	# the shriek is the louder of the Seam's sounds, and only the shriek
	var s = _put(f, "flyer", 900.0)
	await _frames(2)
	EnemyVoice.say(s, "shriek")
	var loud: float = s.moan_player.volume_db
	s.moan_player.stop()
	EnemyVoice.say(s, "idle")
	check(loud > s.moan_player.volume_db + 1.0, "the Seam shrieks louder than it sings, and its next sound is back where it was (%.0f, %.0f dB)" % [loud, s.moan_player.volume_db])
	await _drop(f)


func _test_a_crowd() -> void:
	print("[a crowd is not a choir]")
	var f := _bare()
	var all: Array = []
	for i in 8:
		all.append(_put(f, "standard", 300.0 + 90.0 * i))
	await _frames(2)
	for z in all:
		z.moan_player.stop()
		z.moan_timer = 0.0
	await _frames(2)
	var n := all.filter(func(z): return z.moan_player.playing).size()
	check(n == EnemyVoice.IDLE_AT_ONCE, "eight whose time has come: %d moan" % n)
	var waiting := all.filter(func(z): return not z.moan_player.playing)
	check(waiting.all(func(z): return z.moan_timer > 0.0 and z.moan_timer <= float(EnemyVoice.IDLE_WAIT[1])), "...and the rest try again in a moment")
	for z in all:
		z.moan_player.stop()
		z.moan_timer = 999.0
	var who := Node2D.new()
	f.add_child(who)
	for z in all:
		EnemyMind.spotted(z, who)
	n = all.filter(func(z): return _says(z, "spot")).size()
	check(n == 1, "eight who see you together: one says so (%d)" % n)
	for z in all:
		z.moan_player.stop()
	for z in all:
		EnemyVoice.say(z, "strike")
	n = all.filter(func(z): return _says(z, "strike")).size()
	check(n == EnemyVoice.STRIKES_AT_ONCE, "eight who strike together: %d are heard" % n)
	for z in all:
		EnemyVoice.say(z, "hurt")
	n = all.filter(func(z): return _says(z, "hurt")).size()
	check(n == 8, "...but everyone you hurt is heard (%d)" % n)
	await _drop(f)


func _test_the_silent_two() -> void:
	print("[a newborn half squeals, and so does a Bloated that lets go of the wall]")
	var f := _bare()
	var h = _put(f, "crawler_half", 600.0)
	check(h.moan_player.stream == null, "a half that has just been made has said nothing yet")
	h.begin_emerge(1.0)
	check(_says(h, "born"), "...and squeals as it is thrown out of the puddle")
	var b = _put(f, "crawler", 900.0)
	b.start_on_wall("wall", LINE, "voice")
	check(b.is_on_wall_mode() and b.moan_player.stream == null, "a Bloated on the wall has said nothing yet")
	b.drop_from_wall()
	check(b.wall_mode == "drop" and _says(b, "drop"), "...and squeals as it lets go")
	await _drop(f)


func _test_rooted() -> void:
	print("[the Overgrown Servant is silent in its roots]")
	var f := _bare()
	var z = _put(f, "overgrown", 600.0)
	await _frames(2)
	z.moan_timer = 0.0
	await _frames(20)
	check(z.is_rooted() and not z.moan_player.playing, "rooted, its time comes and goes and it says nothing")
	z.wake()
	check(_says(z, "wake"), "it tears loose with its own sound")
	z._take_root()
	check(z.is_rooted() and not z.moan_player.playing, "...and is silent again the moment it roots")
	await _drop(f)


func _test_splats() -> void:
	print("[what the plants throw lands with a splat]")
	var f := _bare()
	var p := _player(f, 100.0)
	p.untouchable = true
	var b = _put(f, "bulb", 700.0)
	await _frames(2)
	b.burst()
	check(_sounds(f, EnemyVoice.streams("bulb", "burst")).size() == 1, "the Bulb bursts out loud, once for its four globs")
	var most := 0
	for i in 70:
		await get_tree().physics_frame
		most = maxi(most, _sounds(f, EnemyVoice.streams("bulb", "splat")).size())
	check(most >= 2, "...and they land with a splat (%d heard at once)" % most)
	await _drop(f)
	var g := _bare()
	var q := _player(g, 500.0)
	q.untouchable = true
	var s = _put(g, "spitter", 700.0)
	await _frames(2)
	s._deliver_attack(200.0)
	check(_sounds(g, EnemyVoice.streams("spitter", "spit")).size() == 1, "the Pod spits out loud")
	var landed := false
	for i in 90:
		await get_tree().physics_frame
		landed = landed or not _sounds(g, EnemyVoice.streams("spitter", "splat")).is_empty()
	check(landed, "...and the spit lands with one")
	await _drop(g)
	# scenery is silent: the floor that is built under a stair pan or a balcony
	var back := Node2D.new()
	back.set_script(_passive_script())
	add_child(back)
	check(EnemyVoice.at(back, "bulb", "splat", Vector2.ZERO) == null and back.get_child_count() == 0, "nothing on a backdrop floor makes a sound")
	await _drop(back)


func _passive_script() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar passive := true\n"
	s.reload()
	return s


# ------------------------------------------------------------------------------------------------------------------------------------------- fire

func _fire(parent: Node, stage: int, x: float) -> Node:
	var ff = load("res://scripts/fire_field.gd").new()
	ff.stage = stage
	parent.add_child(ff)
	ff.ignite_span(x - 60.0, x + 60.0)
	return ff


func _loop_is(loop, stage: int) -> bool:
	# (a loop is a copy of the recording, so it is known by its length)
	return loop != null and is_instance_valid(loop) and loop.playing and loop.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD \
		and is_equal_approx(loop.stream.get_length(), FireSound.LOOPS[stage].get_length()) and is_equal_approx(loop.pitch_scale, 1.0)


func _test_fire_loops() -> void:
	print("[a light fire crackles, a blaze roars, and a burning flat is heard at all]")
	var level := []
	for stage in [0, 1]:
		var f := _bare()
		var p := _player(f, 600.0)
		p.untouchable = true                         # (the flames are all round it)
		var ff = _fire(f, stage, 640.0)
		await _frames(80)
		check(_loop_is(ff._loop, stage), "a corridor's %s has its own loop" % ["light fire", "blaze"][stage])
		var near: float = ff._loop.volume_db
		level.append(near)
		check(near > float(FireSound.NEAR_DB[stage]) - 6.0 and near <= float(FireSound.NEAR_DB[stage]) + 0.1, "...at its full level beside it (%.0f dB)" % near)
		p.global_position.x = 240.0
		await _frames(40)
		check(ff._loop.volume_db < near - 6.0, "...and fainter from far off (%.0f dB)" % ff._loop.volume_db)
		ff.extinguish_span(0.0, 3000.0)
		await _frames(60)
		check(ff._loop.volume_db < -55.0, "...and gone when it is out (%.0f dB)" % ff._loop.volume_db)
		await _drop(f)
	check(float(level[1]) > float(level[0]) + 4.0, "the blaze is the louder of the two")
	for stage in [0, 1]:
		var f := _bare()
		_player(f, 400.0).untouchable = true
		var af = load("res://scripts/apartment_fire.gd").new()
		af.stage = stage
		af.span0 = 140.0
		af.span1 = 800.0
		af.entrance_x = 200.0
		af.seed_salt = "voice"
		f.add_child(af)
		await _frames(80)
		check(_loop_is(af._loop, stage), "a flat's %s is heard" % ["light fire", "blaze"][stage])
		af.extinguish_at(470.0, 2000.0)
		await _frames(60)
		check(not af.any_burning() and af._loop.volume_db < -55.0, "...until it is out")
		await _drop(f)


func _test_body_alight() -> void:
	print("[a body goes up with one whoomph and crackles as it comes]")
	var f := _bare()
	var z = _put(f, "standard", 600.0)
	await _frames(2)
	FireSound._caught_ms = -100000
	z.on_fire = true
	check(_sounds(f, FireSound.CATCH).size() == 1, "it catches with a whoomph")
	check(_says(z, "hurt"), "...and cries out")
	check(z._fire_fx.get_node_or_null("Crackle") != null and z._fire_fx.get_node("Crackle").playing, "...and its flames crackle")
	z.on_fire = false
	FireSound._caught_ms = -100000
	z.on_fire = true
	check(_sounds(f, FireSound.CATCH).size() == 1, "stumbling out of the flames and in again is not a second whoomph")
	var more: Array = []
	for i in 5:
		more.append(_put(f, "standard" if i < 4 else "big", 700.0 + 60.0 * i))
	await _frames(2)
	FireSound._caught_ms = -100000
	for m in more:
		m.on_fire = true
	check(_sounds(f, FireSound.CATCH).size() == 2, "five lit by one burst go up with one whoomph between them (%d)" % (_sounds(f, FireSound.CATCH).size() - 1))
	var n := get_tree().get_nodes_in_group("body_crackle").size()
	check(n == FireSound.CRACKLES_AT_ONCE, "...and %d of them crackle" % n)
	await _drop(f)


func _test_extinguisher() -> void:
	print("[the canister jets, and the flames hiss where it lands]")
	var f := _bare()
	var p := _player(f, 600.0)
	p.untouchable = true
	var ff = _fire(f, 0, 680.0)
	await _frames(4)
	p._spawn_extinguisher_spray(1.0)
	check(_sounds(f, FireSound.JET).size() == 1, "the canister jets out loud")
	p._jet_no += 1
	p.douse_span(ff, 520.0, 660.0, p._jet_no)
	p.douse_span(ff, 520.0, 720.0, p._jet_no)
	p.douse_span(ff, 520.0, 775.0, p._jet_no)
	check(not ff.any_burning(), "the three waves of one jet put the fire out")
	check(_sounds(f, FireSound.DOUSE).size() == 1, "...with one hiss (%d)" % _sounds(f, FireSound.DOUSE).size())
	p._jet_no += 1
	p.douse_span(ff, 520.0, 775.0, p._jet_no)
	check(_sounds(f, FireSound.DOUSE).size() == 1, "a jet over cold ash does not hiss")
	await _drop(f)


func _test_loops_go_round() -> void:
	print("[a loop goes on after its first pass]")
	var all: Array = [load("res://assets/audio/ambience/rain_loop.wav"), load("res://assets/audio/stealth/heartbeat_deep.wav"), load("res://assets/audio/opening/hum.wav"),
		load("res://assets/audio/fire/mist_loop.wav"), FireSound.LOOPS[0], FireSound.LOOPS[1], EnemyVoice.streams("flyer", "slash_loop")[0]]
	for st in all:
		var l := Sfx.looped(st)
		var whole := int(st.get_length() * float(st.mix_rate))
		check(l.loop_mode == AudioStreamWAV.LOOP_FORWARD and l.loop_begin == 0 and absi(l.loop_end - whole) <= 1 and l != st and st.loop_mode == AudioStreamWAV.LOOP_DISABLED,
			"%s goes round the whole of itself (%.1f s)" % [st.resource_path.get_file(), float(l.loop_end) / float(l.mix_rate)])
	var storm = load("res://scripts/apartment_storm.gd").new()
	add_child(storm)
	await _frames(30)
	check(storm._rain != null and storm._rain.playing and storm._rain.get_playback_position() > 0.1, "the night's rain is falling half a second in (it stopped at once: nobody had ever heard it)")
	storm.free()
	await get_tree().process_frame
