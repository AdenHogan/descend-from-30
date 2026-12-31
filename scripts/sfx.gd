class_name Sfx
extends RefCounted

# THE SMALL TOOLS EVERY SOUND SHARES: one of a list, a loop that goes round, and a sound at a spot. The creatures (scripts/enemy_voice.gd) and the fires (scripts/fire_sound.gd) make theirs with these.


## One of a list of recordings, at random.
static func pick(pool: Array) -> AudioStream:
	return pool[randi() % pool.size()] if not pool.is_empty() else null


## A copy of a loop that goes round (an imported WAV does not, until it is told where its end is).
static func looped(stream: AudioStreamWAV) -> AudioStreamWAV:
	var st: AudioStreamWAV = stream.duplicate()
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(st.get_length() * float(st.mix_rate))
	return st


## A sound at a spot, that frees itself when it ends: it can outlive whatever asked for it (a body that burst, a glob that landed, a fire that went out).
## It belongs to `parent`, never to the scene that happens to be current.
static func at(parent: Node, stream: AudioStream, where: Vector2, db: float = 0.0, pitch: float = 1.0, reach: float = 1000.0, bus: StringName = &"Master") -> AudioStreamPlayer2D:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree() or stream == null:
		return null
	var p := AudioStreamPlayer2D.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = maxf(0.05, pitch)
	p.max_distance = reach
	if AudioServer.get_bus_index(bus) != -1:
		p.bus = bus
	parent.add_child(p)
	p.global_position = where
	p.finished.connect(p.queue_free)
	p.play()
	return p
