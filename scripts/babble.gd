class_name Babble
extends AudioStreamPlayer2D

# THE NEIGHBOURS' VOICES: noises that sound like words (the owner, 2026-12-26: "something like Dave the Diver. Noises that sound like words, recorded and inputted").
#
# Every bubble a neighbour says is spoken: short recorded pieces (assets/audio/voices/, made by tools/cut_voices.py; docs/VOICES.md) strung together to the length of the line, word by word, with its
# commas and stops as breaths and its tune from its punctuation (up at the end of a question, high and loud when they shout). Nobody ever says a real sentence, so a line can be rewritten without recording
# anything again. The same person saying the same line says it the same way.
#
# `plan` decides everything and plays nothing (so a test can read it); this node plays a plan. One per speaker: a new line cuts off the old one, as a new bubble does.

const TABLE := "res://assets/audio/voices/voices.json"
const NAME := "Babble"
## Who sounds like whom: look (NeighbourRig) -> [voice, pitch]. Everybody in the building is one of four recorded people, higher or lower.
const WHO := {
	1: ["w1", 0.98], 2: ["m2", 0.88], 3: ["m1", 1.0], 4: ["w1", 1.08], 5: ["m2", 1.05], 6: ["m1", 1.12], 7: ["w2", 1.12], 8: ["w2", 1.24], 9: ["m1", 1.05], 10: ["m2", 0.94], 11: ["w1", 1.03], 12: ["w2", 1.18],
	21: ["w2", 1.05], 22: ["m2", 0.82], 23: ["m1", 0.93], 24: ["m2", 1.0],
}
const MOODS := {                                    # pitch, how fast, dB, how far it carries
	"talk":  [1.0, 1.0, -1.0, 620.0],
	"shout": [1.16, 1.06, 2.0, 1500.0],
	"quiet": [0.96, 0.94, -7.0, 340.0],
	"hurt":  [1.12, 1.1, -1.0, 800.0],              # one noise, not a sentence
}
const MOOD_OF := {
	"rescue_call": "shout", "help": "shout", "panic": "shout", "bang": "shout", "fire": "shout", "engage": "shout", "attack": "shout", "failing": "shout", "threaten": "shout", "lash_out": "shout", "flee": "shout",
	"ache": "quiet", "peek": "quiet", "freeze": "quiet", "mutter": "quiet",
	"hurt": "hurt", "death": "hurt", "cornered": "shout",
}
const LONGEST := 3.4                                # seconds: past this a long line tails off, though the bubble stays
const GAP_WORD := 0.045
const GAP_COMMA := 0.17
const GAP_STOP := 0.3
const OVERLAP := 0.03                               # pieces of one word run into each other
const TUNE_FALL := 0.07                             # from the first piece of a sentence to its last
const TUNE_ASK := 0.2                               # ...and up on the last of a question

static var _table: Dictionary = {}

var _plan: Array = []
var _t := 0.0
var _i := 0


static func voices() -> Dictionary:
	if _table.is_empty() and FileAccess.file_exists(TABLE):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		if parsed is Dictionary:
			_table = parsed
	return _table


static func who(look: int) -> Array:
	return WHO.get(look, WHO[1 + posmod(look, 12)])


static func mood_of(moment: String, line: String) -> String:
	if MOOD_OF.has(moment):
		return MOOD_OF[moment]
	return "shout" if line.strip_edges().ends_with("!") and line.length() < 40 else "talk"


## How many beats a word has: its runs of vowels.
static func beats(word: String) -> int:
	var n := 0
	var was := false
	var w := word.to_lower()
	for i in w.length():
		var v: bool = "aeiouy".contains(w[i])
		if v and not was:
			n += 1
		was = v
	if n > 1 and w.ends_with("e") and not w.ends_with("le"):
		n -= 1
	return maxi(n, 1) if w.length() > 0 else 0


## The line as it will be spoken: [{f: the piece, at: seconds, pitch, db}]. [] = nothing is said (a stage direction in brackets, or "...").
static func plan(line: String, look: int, mood: String = "talk") -> Array:
	var v: Array = who(look)
	var pieces: Array = voices().get(v[0], {}).get("pieces", [])
	if pieces.is_empty():
		return []
	var m: Array = MOODS.get(mood, MOODS["talk"])
	var spoken := RegEx.create_from_string("\\([^)]*\\)|\\[[^\\]]*\\]").sub(line, " ", true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(line + str(look))
	# the words, and what follows each: "" | "," | "." | "?" | "!"
	var words: Array = []
	for w in RegEx.create_from_string("([A-Za-z0-9'\u2019]+)([^A-Za-z0-9'\u2019]*)").search_all(spoken):
		var after := w.get_string(2)
		var stop := ""
		for c in ["?", "!", ".", "\u2026"]:
			if after.contains(c):
				stop = c if c in ["?", "!"] else "."
				break
		if stop == "" and (after.contains(",") or after.contains(";") or after.contains(":") or after.contains("\u2014") or after.contains(" -")):
			stop = ","
		words.append([beats(w.get_string(1)), stop])
	if mood == "hurt":
		words = words.slice(0, 1)
	var out: Array = []
	var at := 0.0
	var last := ["", ""]
	var from := 0
	while from < words.size() and at < LONGEST:
		var to := from                                                    # one sentence at a time: it has one tune
		while to < words.size() - 1 and not (words[to][1] in [".", "?", "!"]):
			to += 1
		var total := 0
		for i in range(from, to + 1):
			total += int(words[i][0])
		var said := 0
		var ends: String = words[to][1]
		for i in range(from, to + 1):
			var left := int(words[i][0])
			while left > 0 and at < LONGEST:
				var fits := pieces.filter(func(p): return int(p["syl"]) <= left and not (p["f"] in last))
				if fits.is_empty():
					fits = pieces.filter(func(p): return not (p["f"] in last))
				if fits.is_empty():
					fits = pieces
				var p: Dictionary = fits[rng.randi() % fits.size()]
				last = [last[1], p["f"]]
				var through := float(said) / float(maxi(total - 1, 1))
				var tune := 1.0 + TUNE_FALL * (0.5 - through)
				if ends == "?" and said + int(p["syl"]) >= total:
					tune = 1.0 + TUNE_ASK
				elif ends == "!":
					tune += 0.05
				var pitch: float = clampf(float(v[1]) * float(m[0]) * tune * rng.randf_range(0.97, 1.03), 0.5, 2.0)
				out.append({"f": p["f"], "at": at, "pitch": pitch, "db": float(m[2]) + (1.5 if left == int(words[i][0]) else 0.0)})      # (the first beat of a word leans)
				at += maxf(float(p["len"]) / pitch - OVERLAP, 0.05) / float(m[1])
				said += int(p["syl"])
				left -= int(p["syl"])
			at += {"": GAP_WORD, ",": GAP_COMMA}.get(words[i][1], GAP_STOP)
		from = to + 1
	return out


## `speaker` says it, out loud. Returns the voice (null = nothing to say).
static func say(speaker: Node2D, look: int, line: String, mood: String = "talk", softer: float = 0.0) -> Babble:
	if speaker == null or not speaker.is_inside_tree():
		return null
	var b: Babble = speaker.get_node_or_null(NAME)
	var p := plan(line, look, mood)
	if p.is_empty():
		if b != null:
			b.hush()
		return null
	if b == null:
		b = Babble.new()
		b.name = NAME
		b.max_polyphony = 3                                             # (a piece's tail runs under the next)
		speaker.add_child(b)
	for s in p:
		s["db"] = float(s["db"]) + softer
	b.max_distance = float(MOODS.get(mood, MOODS["talk"])[3])
	b._plan = p
	b._t = 0.0
	b._i = 0
	b.set_process(true)
	return b


static var _heard_at := -100000


## Is anybody in the middle of a sentence? (The music steps back while they are: game.gd `_talk_dip`.)
static func anyone_speaking() -> bool:
	return Time.get_ticks_msec() - _heard_at < 400


func speaking() -> bool:
	return _i < _plan.size()


func hush() -> void:
	_plan = []
	_i = 0
	stop()
	set_process(false)


func _process(delta: float) -> void:
	if _i >= _plan.size():
		set_process(false)
		return
	_heard_at = Time.get_ticks_msec()
	_t += delta
	if _t >= float(_plan[_i]["at"]):
		var s: Dictionary = _plan[_i]
		_i += 1
		stream = load("res://assets/audio/voices/%s.wav" % s["f"])
		pitch_scale = s["pitch"]
		volume_db = s["db"]
		play()
