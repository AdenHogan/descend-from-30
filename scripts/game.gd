extends Node

const SCENES = {
	"title": "res://scenes/title_screen.tscn",
	"profiles": "res://scenes/profile_select.tscn",
	"hallway": "res://scenes/hallway.tscn",
	"room": "res://scenes/room.tscn",
	"maintenance": "res://scenes/maintenance.tscn",
	"elevator_interior": "res://scenes/elevator_interior.tscn",
	"lobby": "res://scenes/lobby.tscn",
	"building_floors": "res://scenes/building_floors.tscn"
}

var music_player: AudioStreamPlayer = null          # the exploration bed (dread_loop) — always playing, ducked while a claim wants another mood
var breach_player: AudioStreamPlayer = null         # the breach-room track (breach_loop) — runs only while something claims the "breach" mood
var clear_player: AudioStreamPlayer = null          # the same song, won (breach_clear_loop) — runs only while something claims the "breach_clear" mood
var clear_hit_player: AudioStreamPlayer = null      # the one-shot that lands as the pulse turns into the victory loop

# A dedicated bus for enemy SFX (zombie moans). The stair ascent fades THIS bus
# out as the player climbs away, so the floor's zombies recede without touching
# the music. Everything else stays on Master.
const ENEMY_BUS := "Enemies"
const MUSIC_BUS := "Music"

# --- MUSIC MOODS (owner round 46: "a more pulse pounding track… for entering breach rooms"; round 48l: "keep it on longer… turn that song into a sort of victory song when the room is clear") ---
# One mood plays at a time. A scene that wants a mood CLAIMS it (`music_claim(self, "breach")`) and releases it when its reason is over; a claim
# whose node is freed / out of the tree is dropped on its own, so a scene change, a death or a quit can never leave the pulse stuck on. The newest
# claim wins; with none the mood is "calm". Moods cross-fade in real time (not game time — a slow-motion beat must not stretch a fade) and keep
# running through the pause menu. The calm loop is only DUCKED during a breach (it keeps its place), the breach loop starts over each entry.
# THE PULSE FAMILY: "breach" and "breach_clear" are ONE song in two states (same 140 BPM, same 16 bars, the same kick on every beat; the second has the
# dissonance resolved). Moving between them is a HAND-OVER, not a fade through silence: the incoming loop starts at the very beat the outgoing one is on
# (`_play_in_step`) and they cross in `PULSE_HANDOVER` seconds; going from the fight to the win also fires one hit (`clear_hit_player`).
## `in` / `out` = seconds for the mood to rise to full / fall to silence. The pulse comes in FAST (the first boom + beat must land as the door opens, under the fade
## from black), the bed drops away fast to make room, and each hands back SLOWLY — the bed swells back over 3.2 s, the pulse drains over 3.2 s — the way tension does.
const MUSIC_MOODS := {
	"calm": {"stream": "res://assets/audio/music/dread_loop.ogg", "db": -10.0, "in": 3.2, "out": 0.6},
	"breach": {"stream": "res://assets/audio/music/breach_loop.ogg", "db": -9.0, "in": 0.25, "out": 3.2, "family": "pulse"},
	"breach_clear": {"stream": "res://assets/audio/music/breach_clear_loop.ogg", "db": -9.0, "in": 0.25, "out": 3.2, "family": "pulse"},
	# MUSIC FOR PLACES AND MOMENTS (round 79; tools/gen_music_places.py, docs/AUDIO.md "Which music, where"): `place_mood` says which bed a place has, `drain` = how slowly one bed gives way to another.
	"title": {"stream": "res://assets/audio/music/title_loop.ogg", "db": -8.0, "in": 1.5, "out": 0.6, "bed": true},
	"afternoon": {"stream": "res://assets/audio/music/afternoon_loop.ogg", "db": -9.0, "in": 3.2, "out": 0.6, "bed": true},
	"night": {"stream": "res://assets/audio/music/night_loop.ogg", "db": -8.0, "in": 3.2, "out": 0.6, "bed": true},
	"rot": {"stream": "res://assets/audio/music/rot_loop.ogg", "db": -10.0, "in": 3.2, "out": 0.6, "bed": true},
	"overgrown": {"stream": "res://assets/audio/music/overgrown_loop.ogg", "db": -8.5, "in": 3.2, "out": 0.6, "bed": true},
	"last_floors": {"stream": "res://assets/audio/music/last_floors_loop.ogg", "db": -11.0, "in": 3.2, "out": 0.6, "bed": true},
	"refuge": {"stream": "res://assets/audio/music/refuge_loop.ogg", "db": -10.0, "in": 2.0, "out": 0.6, "bed": true},
	"way_out": {"stream": "res://assets/audio/music/way_out_loop.ogg", "db": -9.0, "in": 1.5, "out": 0.6, "bed": true},
	"after": {"stream": "res://assets/audio/music/after_loop.ogg", "db": -8.0, "in": 2.5, "out": 0.6, "bed": true},
	"hunted": {"stream": "res://assets/audio/music/hunted_loop.ogg", "db": -11.5, "in": 0.8, "out": 4.0},
}
const BED_DRAIN := 3.0                # seconds one bed takes to give way to the next (a pulse coming in clears it in its `out` instead)
const FELL_STREAM := "res://assets/audio/music/fallen_hit.ogg"
## A phrase that plays once over whatever is on: file, dB.
const STINGS := {
	"quest_new": ["res://assets/audio/music/quest_new_hit.ogg", -6.0], "quest_step": ["res://assets/audio/music/quest_step_hit.ogg", -8.0], "quest_done": ["res://assets/audio/music/quest_done_hit.ogg", -5.0],
	"met": ["res://assets/audio/music/met_hit.ogg", -8.0],
}
## The things after you, before the music says so: how many (the Deep counts as two), how near, how long before it starts and how long it holds once they have lost you.
const HUNT_COUNT := 2
const HUNT_NEAR := 460.0
const HUNT_AFTER := 0.7
const HUNT_HOLD := 5.0
const HUNT_LOOK := 0.25
const PULSE_HANDOVER := 0.45          # seconds: one pulse mood giving way to the other (both rise / fall in this)
const CLEAR_HIT_STREAM := "res://assets/audio/music/victory_hit.ogg"
const CLEAR_HIT_DB := -7.0
const SILENT_DB := -80.0
var music_mood := "calm"
var music_fade_scale := 1.0           # tests raise this to cross-fade in a blink
var _music_claims: Array = []         # [{"node": Node, "mood": String}], oldest first
var _mood_gain := {}     # linear 0..1 each mood is currently at
var _music_tick_msec := 0
var _bed_players := {}                # mood -> its player, for the places (`calm`, `breach` and `breach_clear` keep theirs above)
var bed_mood := "calm"                # the bed of the place the player is in: it plays on, ducked, under anything louder
var music_in_tests := false           # a test scene is no place: calm, and nothing hunts, unless a suite asks
var fell := false                     # the player has just died: their music until the next scene
var fell_player: AudioStreamPlayer = null
var _fell_scene := ""
var sting_player: AudioStreamPlayer = null
var last_sting := ""
var _met := {}                         # kind of thing -> it has come for the player before (this sitting)
var _hunt_t := 0.0                    # > 0 counts up to HUNT_AFTER while they are after you
var _hunt_hold := 0.0
var _hunt_look := 0.0
var _last_mood := ""
var clear_hits := 0                   # how many times the win hit has fired (tests)
var last_step_from := ""              # the sibling the last pulse-family start came in beside ("" = it started from its first beat) (tests: a headless player has no real position)


func _ready() -> void:
	# Must keep handling input while the tree is paused, so Esc can un-pause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_enemy_bus()
	_ensure_music_bus()
	_ensure_master_limiter()
	# Background music (assets/audio/music) — lives on this autoload so it survives scene changes and keeps droning through the pause menu.
	for mood in MUSIC_MOODS:
		_mood_gain[mood] = 0.0
	music_player = _make_music_player("MusicPlayer", "calm")
	music_player.play()
	breach_player = _make_music_player("BreachMusicPlayer", "breach")      # silent and stopped until something claims the mood
	clear_player = _make_music_player("BreachClearMusicPlayer", "breach_clear")
	for mood in MUSIC_MOODS:
		if not mood in ["calm", "breach", "breach_clear"]:
			_bed_players[mood] = _make_music_player("Music_" + mood, mood)
	fell_player = AudioStreamPlayer.new()
	fell_player.name = "FellPlayer"
	fell_player.stream = load(FELL_STREAM)
	fell_player.bus = MUSIC_BUS
	fell_player.volume_db = -4.0
	add_child(fell_player)
	sting_player = AudioStreamPlayer.new()
	sting_player.name = "StingPlayer"
	sting_player.bus = MUSIC_BUS
	add_child(sting_player)
	clear_hit_player = AudioStreamPlayer.new()
	clear_hit_player.name = "BreachClearHitPlayer"
	clear_hit_player.stream = load(CLEAR_HIT_STREAM)
	clear_hit_player.bus = MUSIC_BUS
	clear_hit_player.volume_db = CLEAR_HIT_DB
	add_child(clear_hit_player)
	_music_tick_msec = Time.get_ticks_msec()


# THE EXIT NOISE (owner: "clean up this exit noise"). A sound still playing when the tree comes down leaves its playback alive in the audio server: the audio THREAD frees a stopped playback a few mixes after
# the stop, and the process was gone before it did - so every quit printed "ObjectDB instances leaked at exit" + "N resources still in use" (the music's decoder, any sound mid-play), headless test runs included.
# `_exit_tree` stops every player that still holds a playback and gives the mixer those few mixes, bounded: a driver that never mixes cannot hold a quit up.
const EXIT_MIXES := 3               # mixes the audio thread is given to let go of the stopped playbacks (2 was enough on every run measured; 3 for margin)
const EXIT_WAIT_MSEC := 1000        # ... and the longest a quit waits for them (a busy machine mixes late; a mixer that never runs cannot hold a quit up past this)


func _exit_tree() -> void:
	if _stop_every_player(get_tree().root) > 0:
		_let_the_mixer_catch_up()


## Stop every audio player under `n` that still holds a playback (a player that has already left the tree reads `playing == false` but keeps it); how many there were.
func _stop_every_player(n: Node) -> int:
	var stopped := 0
	if (n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D) and n.has_stream_playback():
		n.stop()
		stopped += 1
	for c in n.get_children():
		stopped += _stop_every_player(c)
	return stopped


## Wait (at most EXIT_WAIT_MSEC) until the audio thread has run EXIT_MIXES mixes: the time since the last mix falls each time one has just run.
func _let_the_mixer_catch_up() -> void:
	var mixes := 0
	var last := AudioServer.get_time_since_last_mix()
	var start := Time.get_ticks_msec()
	while mixes < EXIT_MIXES and Time.get_ticks_msec() - start < EXIT_WAIT_MSEC:
		OS.delay_msec(2)
		var now := AudioServer.get_time_since_last_mix()
		if now < last:
			mixes += 1
		last = now


func _make_music_player(node_name: String, mood: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	var stream = load(String(MUSIC_MOODS[mood]["stream"]))
	if stream != null and "loop" in stream:
		stream.loop = true
	p.stream = stream
	p.bus = MUSIC_BUS
	p.volume_db = float(MUSIC_MOODS[mood]["db"]) if mood == "calm" else SILENT_DB
	add_child(p)
	return p


func _ensure_enemy_bus() -> void:
	# There's no bus layout resource, so create the enemy bus at runtime and
	# route it to Master. Idempotent — safe if it already exists.
	if AudioServer.get_bus_index(ENEMY_BUS) != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, ENEMY_BUS)
	AudioServer.set_bus_send(idx, "Master")


func _ensure_music_bus() -> void:
	if AudioServer.get_bus_index(MUSIC_BUS) != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, MUSIC_BUS)
	AudioServer.set_bus_send(idx, "Master")


## The last net under every sound (owner round 46: "static and noise"): several loud sounds at once (a crowd's moans, a gunshot over a door slam) used to sum
## past full scale on the Master bus and hard-CLIP, which is a crackle. A limiter on Master rounds those peaks off instead. Idempotent.
func _ensure_master_limiter() -> void:
	var master := AudioServer.get_bus_index("Master")
	for i in range(AudioServer.get_bus_effect_count(master)):
		if AudioServer.get_bus_effect(master, i) is AudioEffectLimiter:
			return
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -1.0
	lim.threshold_db = -4.0
	AudioServer.add_bus_effect(master, lim)


## Ask for a music mood on behalf of `node` ("breach"). The newest claim wins; the claim ends with `music_release(node)` or when the node is freed.
func music_claim(node: Node, mood: String) -> void:
	if node == null or not MUSIC_MOODS.has(mood):
		return
	music_release(node)
	_music_claims.append({"node": node, "mood": mood})


func music_release(node: Node) -> void:
	for i in range(_music_claims.size() - 1, -1, -1):
		if _music_claims[i]["node"] == node:
			_music_claims.remove_at(i)


## The mood the claims ask for right now ("calm" with none). Dead claims are dropped here — a freed node, or one no longer in the tree.
func wanted_music_mood() -> String:
	for i in range(_music_claims.size() - 1, -1, -1):
		var n = _music_claims[i]["node"]
		if not is_instance_valid(n) or not (n as Node).is_inside_tree():
			_music_claims.remove_at(i)
	if fell:
		return "after"
	if not _music_claims.is_empty():
		return String(_music_claims[_music_claims.size() - 1]["mood"])
	return "hunted" if _hunt_hold > 0.0 else bed_mood


## The bed a place has. `scene` = the file of the scene on screen ("" = between two: the last one stays).
func place_mood(scene: String, floor_num: int, run: int) -> String:
	match scene.get_file().get_basename():
		"title_screen", "profile_select":
			return "title"
		"merchant", "maintenance", "elevator_interior":
			return "refuge"
		"lobby":
			return "way_out"
		"game_over":
			return "way_out" if String(WorldState.run_outcomes.back()) == "survived" else "after"
		"hallway", "building_floors", "room":
			if floor_num <= 5:
				return "last_floors"
			if floor_num <= 12:
				return "overgrown"
			if floor_num <= 20:
				return "rot"
			return "night" if run >= 3 else ("afternoon" if run == 2 else "calm")
	return bed_mood if scene == "" else "calm"


## The scene on screen. (Asked for the music alone, which belongs to the screen and to no node: a pan's backdrop is not it, and mid-change there is none.)
func _scene_on_screen() -> String:
	var cs := get_tree().current_scene
	return cs.scene_file_path if cs != null else ""


## The player has died: a low hit, then the piano, until the scene changes.
func music_fell() -> void:
	if fell:
		return
	fell = true
	_fell_scene = _scene_on_screen()
	fell_player.play()


## A short phrase over the music. A new one takes the place of the last.
func music_sting(what: String) -> void:
	if not STINGS.has(what) or sting_player == null:
		return
	last_sting = what
	sting_player.stream = load(STINGS[what][0])
	sting_player.volume_db = STINGS[what][1]
	sting_player.play()


## The first of each kind to come for the player is marked. Not where something louder is claimed (a breach room is its own welcome).
func _first_of_its_kind(z: Node) -> void:
	var kind: String = EnemyVoice.kind_of(z)
	if _met.has(kind):
		return
	_met[kind] = true
	if _music_claims.is_empty() and not fell:
		music_sting("met")


## How many of the things are after the player, near enough to matter (the Deep counts as two). None while the player is hidden, dead or changing floors.
func hunters() -> int:
	var p = get_tree().get_first_node_in_group("player")
	if not (p is Node2D) or p.get("is_dead") == true or p.get("escaping") == true or Transition.busy or p.get("hide_spot") != null:
		return 0
	var n := 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is Node2D and z.get("is_dead") != true and str(z.get("state")) in ["chase", "attack"] and z.can_process() and z.is_physics_processing() \
				and absf(z.global_position.x - p.global_position.x) <= HUNT_NEAR and absf(z.global_position.y - p.global_position.y) < 90.0:
			n += 2 if z.is_in_group("big_zombie") else 1
			_first_of_its_kind(z)
	return n


## One look at who is after the player: it takes HUNT_AFTER of it to start the music and HUNT_HOLD without it to let go.
func _hunt_tick(dt: float) -> void:
	_hunt_look += dt
	if _hunt_look < HUNT_LOOK:
		return
	if hunters() >= HUNT_COUNT:
		_hunt_t += _hunt_look
		if _hunt_t >= HUNT_AFTER:
			_hunt_hold = HUNT_HOLD
	else:
		_hunt_t = 0.0
		_hunt_hold = maxf(0.0, _hunt_hold - _hunt_look)
	_hunt_look = 0.0


func _place_tick(dt: float) -> void:
	var scene := _scene_on_screen()
	if fell and scene != "" and (scene != _fell_scene or get_tree().get_first_node_in_group("player") == null or get_tree().get_first_node_in_group("player").get("is_dead") != true):
		fell = false                                                          # (the next character has woken, or the end card is up)
	if scene.begins_with("res://tests/") or scene.begins_with("res://tools/"):
		if not music_in_tests:
			bed_mood = "calm"
			return
	else:
		bed_mood = place_mood(scene, WorldState.current_floor, WorldState.current_run)
	if not get_tree().paused:
		_hunt_tick(dt)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := minf(float(now - _music_tick_msec) / 1000.0, 0.25)             # real seconds, clamped (a hitch must not jump a fade)
	_music_tick_msec = now
	if music_player == null:
		return
	_place_tick(dt)
	music_mood = wanted_music_mood()
	if _last_mood == "":
		_mood_gain[music_mood] = 1.0                                          # the first thing heard is not faded up out of something else
	if music_mood == "breach_clear" and _last_mood == "breach":
		_play_clear_hit()                                                     # the last one fell: the song turns, once
	_last_mood = music_mood
	for mood in _mood_gain.keys():
		var want := 1.0 if mood == music_mood else 0.0
		var g: float = _mood_gain[mood]
		var span: float = PULSE_HANDOVER if _is_handover(mood) else float(MUSIC_MOODS[mood]["in" if want > g else "out"])
		if want < g and _is_bed(mood) and _is_bed(music_mood):
			span = BED_DRAIN
		g = move_toward(g, want, dt * music_fade_scale / span)
		_mood_gain[mood] = g
	_talk_dip = move_toward(_talk_dip, TALK_DIP_DB if Babble.anyone_speaking() else 0.0, dt * (40.0 if Babble.anyone_speaking() else 9.0))
	_apply_music_levels()


# The music steps back while somebody is talking (round 87, owner: "the NPC voices are too low under the music").
const TALK_DIP_DB := -9.0
var _talk_dip := 0.0


func _is_bed(mood: String) -> bool:
	return mood == "calm" or MUSIC_MOODS[mood].get("bed", false)


## The family a mood belongs to ("" for the bed, which is its own thing).
func mood_family(mood: String) -> String:
	return String(MUSIC_MOODS[mood].get("family", "")) if MUSIC_MOODS.has(mood) else ""


## Is `mood` part of a hand-over inside the pulse family right now — the wanted mood is a pulse mood, and `mood` is either the one rising while its sibling is still sounding, or the sibling giving way?
func _is_handover(mood: String) -> bool:
	var fam := mood_family(mood)
	if fam == "" or mood_family(music_mood) != fam:
		return false
	if mood != music_mood:
		return true                                                           # the sibling falling away
	for other in _mood_gain.keys():
		if other != mood and mood_family(String(other)) == fam and float(_mood_gain[other]) > 0.001:
			return true                                                       # the wanted one rising while its sibling still sounds
	return false


func _player_for(mood: String) -> AudioStreamPlayer:
	match mood:
		"calm":
			return music_player
		"breach":
			return breach_player
		"breach_clear":
			return clear_player
	return _bed_players.get(mood)


func _apply_music_levels() -> void:
	# Start before stopping: a loop coming in beside a sibling that falls silent on this very frame must still find it playing, to step in on its beat.
	for mood in _mood_gain.keys():
		var p: AudioStreamPlayer = _player_for(String(mood))
		if p != null and mood != "calm" and float(_mood_gain[mood]) > 0.001 and not p.playing:
			_play_in_step(String(mood), p)
	for mood in _mood_gain.keys():
		var p: AudioStreamPlayer = _player_for(String(mood))
		if p == null:
			continue
		var g: float = _mood_gain[mood]
		if g <= 0.001:
			p.volume_db = SILENT_DB
			if mood != "calm" and mood != bed_mood and p.playing:
				p.stop()                                                      # the pulse starts again from its first beat on the next entry
			continue
		p.volume_db = float(MUSIC_MOODS[mood]["db"]) + linear_to_db(g) + _talk_dip


## Start a pulse-family loop: beside a sibling that is already sounding, on the very beat it is on (they share a tempo, a grid and a length); alone, from its first beat.
func _play_in_step(mood: String, p: AudioStreamPlayer) -> void:
	var fam := mood_family(mood)
	last_step_from = ""
	for other in _mood_gain.keys():
		if other == mood or fam == "" or mood_family(String(other)) != fam:
			continue
		var sib: AudioStreamPlayer = _player_for(String(other))
		if sib != null and sib.playing and p.stream != null:
			last_step_from = String(other)
			p.play(step_position(sib.get_playback_position() + AudioServer.get_time_since_last_mix(), p.stream.get_length()))
			return
	p.play()


## Where in a loop of `length` seconds a player must start to be on the beat a sibling is on at `at` seconds in (the loops share a tempo and a length; a longer sibling wraps).
static func step_position(at: float, length: float) -> float:
	return fmod(maxf(at, 0.0), length) if length > 0.0 else 0.0


func _play_clear_hit() -> void:
	clear_hits += 1
	if clear_hit_player != null:
		clear_hit_player.play()


func _input(event: InputEvent) -> void:
	# PauseMenu is an autoload now (not embedded in every scene), so it no
	# longer blankets the editor viewport and each world scene stays editable.
	if not HUD.visible or event.is_echo():
		return
	# Typing into a text box (a profile name, a dev prompt) is never a command.
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	# THE PAUSE KEY (Esc / Start by default) opens the pause menu or steps back out of whatever is open.
	# Esc ALSO always works, whatever `pause` is bound to — the way back to a menu can never be unbound.
	# BACK (ui_cancel — Esc, or B on a pad) only ever CLOSES something: B is also "push" in play, so it
	# must never open the pause menu on its own.
	var is_pause: bool = event.is_action_pressed("pause") \
		or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE)
	var is_back: bool = event.is_action_pressed("ui_cancel")
	if event.is_action_pressed("open_journal") and not is_pause:
		_toggle_journal()
		return
	if not (is_pause or is_back):
		return
	# The character journal is a pausing overlay of its own: ESC closes IT first. This handler
	# runs before the journal's own input, so without this ESC opened the pause menu ON TOP of
	# the journal — and Resume then unpaused the live game behind a still-open journal.
	# Any open modal panel (the workbench, …) closes first, same as the journal below.
	for m in get_tree().get_nodes_in_group("modal_panel"):
		if m.visible and m.has_method("close"):
			m.close()
			get_viewport().set_input_as_handled()
			return
	var journal = HUD.get("character_panel")
	if journal != null and is_instance_valid(journal) and journal.visible:
		journal.close()
		get_viewport().set_input_as_handled()
		return
	# Back (B) also closes a search panel — it is how a pad leaves one without taking anything.
	if is_back and not is_pause and not PauseMenu.visible and WorldState.loot_open:
		get_tree().call_group("loot_ui", "leave")
		get_viewport().set_input_as_handled()
		return
	if is_pause and not PauseMenu.visible and between_places():
		get_viewport().set_input_as_handled()
		return
	if is_pause or PauseMenu.visible:
		PauseMenu.handle_cancel()
		get_viewport().set_input_as_handled()


## Nobody is anywhere yet: the last beat of a death, a black fade, a pan between two floors or balconies. No menu opens in it - Save and Quit here wrote down half a crossing, or went to the
## title with the game over still running behind it (it then threw the player back into a hallway), and Quit without saving walked away from the death.
func between_places() -> bool:
	if Transition.busy or StairPan.panning or BalconyPan.panning:
		return true
	var p = get_tree().get_first_node_in_group("player")
	return p != null and (p.get("is_dead") == true or p.get("escaping") == true)


## The journal key: opens the book, or closes it if it is already open. Refuses while anything else owns the screen.
func _toggle_journal() -> void:
	var journal = HUD.get("character_panel")
	if journal == null or not is_instance_valid(journal):
		return
	if journal.visible:
		journal.close()
		get_viewport().set_input_as_handled()
		return
	if PauseMenu.visible or get_tree().paused or WorldState.loot_open or between_places():
		return
	for m in get_tree().get_nodes_in_group("modal_panel"):
		if m.visible:
			return
	HUD.open_character_panel()
	get_viewport().set_input_as_handled()

func go_to_scene(scene_name: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENES[scene_name])

func new_game() -> void:
	# Fade the menu out to black first, THEN start: the run opens on its own black cold open
	# (intro_overlay), so the reveal below is invisible — it just hands black to black instead
	# of the menu hard-cutting away. (The cold open waits while Transition is busy.)
	await Transition.cover(0.45)
	WorldState.packless_rule = true          # every real game starts with pockets only (docs/BACKPACK.md)
	WorldState.story_rule = true             # …and each run opens on its own character's story (docs/CHARACTER_STORIES.md)
	WorldState.survivor_rule = true          # …and the building holds its survivors and quest givers (docs/NPC_AI.md, docs/QUESTS.md)
	WorldState.follow_rule = true            # …and the dead that are chasing you may follow you into a flat (WorldState "FLAT FOLLOWERS")
	WorldState.plant_rule = true             # …and a floor from 12 down may be held by a Bulb, with the parts of a molotov on the floor for it (scripts/plant_sites.gd)
	WorldState.new_game()
	HUD.show_hud()
	go_to_scene("hallway")
	await get_tree().process_frame
	await get_tree().process_frame
	await Transition.reveal(0.2)

func continue_game() -> void:
	var scene_path = WorldState.load_game()
	if scene_path == "":
		return
	get_tree().paused = false
	# Loading a save opens on the exterior shot in the SAVE's run (its light, its damage, the floors that are really burning) — then
	# the saved scene comes up out of black. A missing piece of art just loads, as before.
	var Seq := preload("res://scripts/opening_sequence.gd")
	var seq: Node = null
	if Seq.available():
		await Transition.cover(0.45)
		seq = Seq.new()
		get_tree().root.add_child(seq)
		if seq.ext != null and is_instance_valid(seq.ext):
			await Transition.reveal(0.05)
			await seq.finished
			await Transition.cover(0.05)
	HUD.show_hud()
	get_tree().change_scene_to_file(scene_path)
	if seq != null:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(seq):
			seq.queue_free()
		await Transition.reveal(0.5)

func save_and_quit(go_to_desktop: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player:
		var at: Vector2 = player.lane_position() if player.has_method("lane_position") else player.global_position
		WorldState.saved_player_x = at.x
		WorldState.saved_player_y = at.y
		# Remember if we were out on a balcony plane, so the load can re-establish
		# it (the saved Y alone can't — see player.restore_balcony_plane).
		WorldState.saved_on_balcony_plane = bool(player.get("on_balcony_plane"))
	var scene_path = get_tree().current_scene.scene_file_path
	WorldState.save_game(scene_path)
	get_tree().paused = false
	HUD.hide_hud()
	if go_to_desktop:
		get_tree().quit()
	else:
		go_to_scene("title")

func quit_without_saving() -> void:
	# Returns to title WITHOUT touching the save file — the player keeps whatever
	# they last saved. (Permadeath on death is handled separately in game_over.)
	HUD.hide_hud()
	go_to_scene("title")

func game_over() -> void:
	# A character of the arc has died. Per docs/THREE_RUN_ARC.md a death is NOT the
	# end of the session — it triggers the SAME time skip an exit does, and the next
	# character takes over. Only when the THIRD character falls is the playthrough
	# truly over (a dead character leaves a recoverable corpse — store step 7, future).
	WorldState.set_run_outcome(WorldState.current_run, "dead")
	# Record the fallen character's body so the NEXT character can recover its notes + items
	# (STORE_DESIGN step 7). Only when there IS a next character — the 3rd death ends the arc,
	# with no one to recover into. Captured now, while the player node + this run's
	# inventory/wallet still exist (advance_run wipes them below).
	if WorldState.current_run < WorldState.RUN_NAMES.size():
		var dead = get_tree().get_first_node_in_group("player")
		if dead != null:
			var scene_path: String = get_tree().current_scene.scene_file_path
			var apt: String = WorldState.current_apartment_id if scene_path == SCENES["room"] else ""
			# FEET, not origin — the body must lie on the floor line, not float above it.
			var feet: Vector2 = dead.feet_position() if dead.has_method("feet_position") \
				else dead.global_position + Vector2(0, WorldState.PLAYER_FEET_OFFSET)
			var spr = dead.get("animated_sprite")
			var fell_left: bool = spr is AnimatedSprite2D and spr.flip_h                # (the body lies the way they were facing)
			WorldState.record_player_corpse(WorldState.current_floor, scene_path, apt, feet, fell_left)
	get_tree().paused = false
	# THE END CARD: fade to black on "YOU DIED — <name> fell on Floor N." (the bookend to the
	# cold open every run starts with). It leaves the screen BLACK, so advance_run()'s world
	# mutation (new barricades/props/door states) never pops in over the death scene.
	var here: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	var who: String = WorldState.character_display_name(WorldState.current_character())
	if not await Transition.end_card(TutorialManager.LINES["end_died"],
			"%s fell %s." % [who, WorldState.place_in_words(here)], Transition.END_DIED_COLOR):
		await Transition.cover()
	var arc_over: bool = WorldState.advance_run()
	if arc_over:
		# The final character has fallen — the playthrough ends. Reveal onto the game-over card.
		WorldState.finish_session()      # score the session → Descent Valour + the perk offer
		WorldState.delete_save()
		HUD.hide_hud()
		get_tree().change_scene_to_file("res://scenes/game_over.tscn")
		await get_tree().process_frame
		await get_tree().process_frame
		await Transition.reveal()
		return
	# The next character wakes at Floor 30 after the skip. Persist the fresh run
	# WITHOUT recording the dead scene's zombies, then time-skip into the hallway.
	WorldState.save_game("res://scenes/hallway.tscn", false)
	Transition.to_run_start("res://scenes/hallway.tscn")   # → the cold open's time card
