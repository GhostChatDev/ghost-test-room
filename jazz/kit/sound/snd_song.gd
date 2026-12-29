class_name SndSong
extends RefCounted
## Tunes as lines of text, five channels like an old console: two pulses, one wave (bass), one noise (hats), one of
## drum samples. The text is turned into notes (parse), checked in plain words (problems) and rendered to a loop.
##
##   title Night Market            bpm 132            echo 0.75 0.3        (after 3/4 of a beat, at 30 %)
##   voice lead pulse duty=0.25 decay=3 sustain=0.6 vib=0.2 vib_hz=6       (fields of SndChip.VOICE, or change a ready one)
##   A p1 @lead o5 l8 | e4. d c <a> r a | {ace}2 r2 |                     pattern A, channel p1 p2 w n d
##   play A A B                                                            the order; the end runs into the start
##
## Notes: a-g, + or - for half notes, a length (4 = quarter), dots, ^8 to hold on. o5 octave, < > octave down and up,
## l8 usual length, v0..v15 loudness, @name voice, r rest, {ace} chord as a fast arpeggio, [ ... ]4 again and again.
## On n, d and h the letters are: k kick, s snare, t low tom, m high tom, c clap, y cymbal, h hat, o open hat.
## Every | is checked: a bar must be exactly full.
## A tune in layers for SndBand may use more channels: o1 o2 organs ({ace} there sounds as a whole chord), b a bell, h hats beside a
## ticking clock on n (i tick, u tock). Lines that begin with a word of BAND are kept in `band` for it.

const FOLDER: String = "res://kit/sound/songs/"
const NAMES: Array[String] = ["menu", "fight_1", "fight_2", "run_gun", "blade", "castle", "town", "boss"]
const RATE: int = 22050
const CHANNELS: Dictionary = {"p1": 0.30, "p2": 0.21, "w": 0.42, "n": 0.20, "d": 0.62, "o1": 0.26, "o2": 0.26, "b": 0.30, "h": 0.20}   # loudness in the mix
const ECHO: Array[String] = ["p1", "p2", "b"]     # these are heard again from the walls
const BEATS: Array[String] = ["n", "d", "h"]      # these take the letters of DRUMS
const BAND: Array[String] = ["layer", "chords", "phrase", "sting", "shot", "mood"]
const MORE: Array[String] = ["glide", "ring", "bright", "whole"]     # fields beside SndChip.VOICE; ring: s a note sounds on; whole: 1 = chord at once
const WHOLE: int = 960            # ticks in a whole note
const GATE: float = 0.93          # part of a note's time that sounds
const LOUD: float = 0.17          # average level of a finished tune
const STEP_OF: Dictionary = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}

const VOICES: Dictionary = {
	"lead": {"wave": "pulse", "duty": 0.25, "decay": 3.0, "sustain": 0.55, "vib": 0.22, "vib_hz": 6.0, "vib_wait": 0.16, "release": 0.03},
	"soft": {"wave": "pulse", "duty": 0.5, "decay": 2.5, "sustain": 0.45, "vib": 0.15, "vib_hz": 5.0, "vib_wait": 0.2, "release": 0.05, "lp": 2600.0},
	"brass": {"wave": "pulse", "duty": 0.12, "duty1": 0.4, "attack": 0.012, "decay": 2.0, "sustain": 0.7, "vib": 0.2, "vib_hz": 5.5, "vib_wait": 0.25, "release": 0.03},
	"pluck": {"wave": "pulse", "duty": 0.25, "duty1": 0.5, "decay": 9.0, "sustain": 0.05, "release": 0.03},
	"harpsi": {"wave": "pulse", "duty": 0.1, "decay": 7.0, "sustain": 0.12, "release": 0.03},
	"organ": {"wave": "wave", "decay": 1.0, "sustain": 0.8, "vib": 0.1, "vib_hz": 5.5, "vib_wait": 0.1, "attack": 0.01, "release": 0.05},
	"flute": {"wave": "tri", "attack": 0.03, "decay": 1.0, "sustain": 0.8, "vib": 0.3, "vib_hz": 5.2, "vib_wait": 0.22, "release": 0.06, "vol": 1.35},
	"stab": {"wave": "pulse", "duty": 0.5, "decay": 11.0, "sustain": 0.1, "release": 0.02, "arp_hz": 60.0},
	"pad": {"wave": "pulse", "duty": 0.5, "attack": 0.02, "decay": 1.5, "sustain": 0.6, "release": 0.05, "arp_hz": 36.0, "lp": 1800.0, "vol": 0.9},
	"crunch": {"wave": "pulse", "duty": 0.38, "decay": 6.0, "sustain": 0.3, "release": 0.02, "arp_hz": 75.0, "drive": 0.8, "lp": 3200.0},
	"growl": {"wave": "saw", "decay": 2.0, "sustain": 0.6, "drive": 1.5, "lp": 2800.0, "lp1": 1200.0, "bend": 6.0, "vib": 0.25, "vib_hz": 6.5, "vib_wait": 0.2, "vol": 0.8, "release": 0.02},
	"bass": {"wave": "wave", "decay": 4.0, "sustain": 0.5, "release": 0.015},
	"slap": {"wave": "wave", "decay": 9.0, "sustain": 0.2, "release": 0.015, "drive": 1.2},
	"wire": {"wave": "wire", "decay": 2.4, "bright": 0.5, "ring": 0.45, "release": 0.2, "vol": 1.1},
	"bell": {"wave": "bell", "decay": 1.5, "ring": 1.6, "release": 0.6, "attack": 0.001},
	"pipes": {"wave": "pipe", "attack": 0.06, "ring": 0.12, "release": 0.16, "whole": 1.0},
	"tuba": {"wave": "tri", "decay": 5.0, "sustain": 0.35, "release": 0.03, "vol": 1.15},
}
const TICK: Array = [[1.0, 1.0, 1.0], [1.63, 0.7, 1.3], [2.71, 0.4, 1.8]]
const DRUMS: Dictionary = {
	"k": [{"wave": "sine", "f0": 190.0, "f1": 46.0, "bend": 30.0, "len": 0.2, "decay": 13.0, "vol": 1.1}, {"wave": "noise", "f0": 9000.0, "len": 0.012, "vol": 0.35}],
	"s": [{"wave": "noise", "f0": 11000.0, "f1": 7000.0, "len": 0.16, "decay": 21.0, "vol": 0.62}, {"wave": "tri", "f0": 260.0, "f1": 170.0, "bend": 40.0, "len": 0.08, "decay": 26.0, "vol": 0.7}],
	"t": [{"wave": "sine", "f0": 170.0, "f1": 78.0, "bend": 14.0, "len": 0.24, "decay": 11.0, "vol": 0.95}],
	"m": [{"wave": "sine", "f0": 270.0, "f1": 130.0, "bend": 14.0, "len": 0.2, "decay": 12.0, "vol": 0.85}],
	"c": [{"wave": "noise", "f0": 8000.0, "len": 0.02, "decay": 60.0, "vol": 0.6, "hp": 700.0}, {"wave": "noise", "f0": 8000.0, "at": 0.022, "len": 0.12, "decay": 26.0, "vol": 0.7, "hp": 700.0}],
	"y": [{"wave": "noise", "f0": 20000.0, "len": 0.8, "decay": 4.5, "vol": 0.8, "hp": 2500.0}],
	"h": [{"wave": "noise", "f0": 21000.0, "len": 0.045, "decay": 60.0, "vol": 0.75, "hp": 5000.0}],
	"i": [{"wave": "modes", "modes": TICK, "f0": 2093.0, "len": 0.06, "attack": 0.0005, "decay": 75.0, "vol": 1.0}, {"wave": "noise", "f0": 21000.0, "len": 0.008, "attack": 0.0005, "vol": 0.5, "hp": 3000.0}],
	"u": [{"wave": "modes", "modes": TICK, "f0": 1568.0, "len": 0.08, "attack": 0.0005, "decay": 60.0, "vol": 0.9}, {"wave": "noise", "f0": 15000.0, "len": 0.008, "attack": 0.0005, "vol": 0.4, "hp": 2000.0}],
	"o": [{"wave": "noise", "f0": 21000.0, "len": 0.22, "decay": 13.0, "vol": 0.7, "hp": 4500.0}],
}

var title: String = ""
var bpm: float = 120.0
var echo_beats: float = 0.75
var echo_gain: float = 0.0
var voices: Dictionary = VOICES.duplicate(true)
var order: PackedStringArray = []
var patterns: Dictionary = {}          # name -> {channel -> [notes]}; a note is {at, len, midi, chord, voice, vol, drum}
var pattern_ticks: Dictionary = {}
var band: Array[PackedStringArray] = []   # lines for SndBand, cut into words
var problems: Array[String] = []


## The finished loop on disk: one channel, 22,050 Hz, 8 bits, about 0.7 MB each. Rendering at the start of a game was
## the other way; it takes about 1 s for a tune here, 5 s on a phone, and a web game has no second thread for it.
static func path(id: String) -> String:
	return FOLDER + id + ".wav"


static func from_file(path: String) -> SndSong:
	return parse(FileAccess.get_file_as_string(path))


static func parse(text: String) -> SndSong:
	var song := SndSong.new()
	var lines := {}                     # "A p1" -> all its text
	for line in text.split("\n"):
		var words := line.strip_edges().split(" ", false)
		if words.is_empty() or words[0].begins_with("#"):
			continue
		match words[0]:
			"title": song.title = " ".join(words.slice(1))
			"bpm": song.bpm = float(words[1])
			"echo":
				song.echo_beats = float(words[1])
				song.echo_gain = float(words[2])
			"voice": song._voice(words)
			"play": song.order.append_array(words.slice(1))
			_ when words[0] in BAND: song.band.append(words)
			_:
				if words.size() < 3 or not CHANNELS.has(words[1]):
					song.problems.append("'%s' is not a line this format knows" % line.left(40))
				else:
					var key := words[0] + " " + words[1]
					lines[key] = lines.get(key, "") + " " + " ".join(words.slice(2))
	for key: String in lines:
		song._pattern(key.get_slice(" ", 0), key.get_slice(" ", 1), lines[key])
	song._check()
	return song


func seconds(only: String = "") -> float:
	var ticks := 0
	for name in ([only] if only != "" else order):
		ticks += pattern_ticks.get(name, 0)
	return ticks * 240.0 / bpm / WHOLE


## Every note of the whole tune in playing order, with "t" in seconds and its channel.
func notes(channel: String = "", only: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tick := 0
	for name in ([only] if only != "" else order):
		for c: String in patterns.get(name, {}):
			if channel == "" or c == channel:
				for n: Dictionary in patterns[name][c]:
					out.append(n.merged({"t": (tick + n.at) * 240.0 / bpm / WHOLE, "s": n.len * 240.0 / bpm / WHOLE, "channel": c}))
		tick += pattern_ticks.get(name, 0)
	return out


## The finished loop. Notes, echo and drum tails that pass the end go on at the start, so the seam cannot be heard.
func render(rate: int = RATE) -> PackedFloat32Array:
	var out := part(CHANNELS.keys(), rate)
	var sum := 0.0
	for x in out:
		sum += x * x
	var gain := LOUD / maxf(sqrt(sum / out.size()), 0.0001)
	for i in out.size():
		out[i] = tanh(out[i] * gain * 1.1) * 0.93
	return out


## Some of the channels, or a pattern outside of `play`, as they are: parts of a tune add up to the whole.
func part(channels: Array, rate: int = RATE, only: String = "") -> PackedFloat32Array:
	var tune := SndChip.silence(seconds(only), rate)
	var beat := SndChip.silence(seconds(only), rate)
	var kit := {}
	var before := {}
	for n in notes("", only):
		if not n.channel in channels:
			continue
		var loud: float = CHANNELS[n.channel] * n.vol
		if n.drum != "":
			if not kit.has(n.drum):
				kit[n.drum] = SndChip.silence(0.85 if n.drum == "y" else 0.26, rate)
				for v: Dictionary in DRUMS[n.drum]:
					SndTone.voice(kit[n.drum], rate, v)
			_mix(beat, kit[n.drum], int(n.t * rate), loud)
			continue
		var v: Dictionary = voices[n.voice].duplicate()
		var hz := 440.0 * pow(2.0, (n.midi - 69) / 12.0)
		v.merge({"at": n.t, "len": n.s * GATE + v.get("ring", 0.0), "vol": loud * v.get("vol", 1.0), "f0": hz, "arp": n.chord}, true)
		if v.get("glide", 0.0) > 0.0 and before.has(n.channel):
			v.merge({"f0": before[n.channel], "f1": hz, "bend": 4.0 / v.glide}, true)
		before[n.channel] = hz
		if v.get("whole", 0.0) > 0.0 and not n.chord.is_empty():
			v.vol /= sqrt(n.chord.size())
			for up: int in n.chord:
				SndTone.voice(beat, rate, v.merged({"f0": hz * pow(2.0, up / 12.0), "arp": []}, true), only == "")
		else:
			SndTone.voice(tune if n.channel in ECHO else beat, rate, v, only == "")
	var size := tune.size()
	var late := int(echo_beats * 60.0 / bpm * rate)
	for i in size:
		if only == "" or i >= 2 * late:
			beat[i] += tune[i] + echo_gain * (tune[i - late] + echo_gain * tune[i - 2 * late])   # below 0 counts from the end
		else:
			beat[i] += tune[i] + (echo_gain * tune[i - late] if i >= late else 0.0)
	return beat


func _mix(out: PackedFloat32Array, part: PackedFloat32Array, at: int, loud: float) -> void:
	var size := out.size()
	for i in part.size():
		out[(at + i) % size] += part[i] * loud


func _voice(words: PackedStringArray) -> void:
	var v: Dictionary = voices.get(words[1], {}).duplicate()
	for w in words.slice(2):
		if w.contains("="):
			var field := w.get_slice("=", 0)
			if not SndChip.VOICE.has(field) and not field in MORE:
				problems.append("voice %s: there is no field '%s'" % [words[1], field])
			v[field] = float(w.get_slice("=", 1))
		elif SndChip.WAVES.has(w) or SndTone.MODES.has(w) or w == "wire":
			v.wave = w
		elif voices.has(w):
			v = voices[w].duplicate()
		else:
			problems.append("voice %s: '%s' is no wave and no voice" % [words[1], w])
	voices[words[1]] = v


func _pattern(name: String, channel: String, text: String) -> void:
	var where := "%s %s" % [name, channel]
	var found: Array[Dictionary] = []
	var drums := channel in BEATS
	var state := {"octave": 4, "length": WHOLE / 8, "vol": 1.0, "voice": "bass" if channel == "w" else "lead"}
	var tick := 0
	var bar := 0
	var s := _unroll(text, where)
	var i := 0
	while i < s.length():
		var c := s[i]
		i += 1
		if c == " ":
			continue
		if c == "|":
			if tick % WHOLE != 0:
				problems.append("%s: bar %d is not full or too long (%.3f of a whole note over)" % [where, bar + 1, float(tick % WHOLE) / WHOLE])
				tick = roundi(float(tick) / WHOLE) * WHOLE
			bar = tick / WHOLE
		elif c == "<" or c == ">":
			state.octave += 1 if c == ">" else -1
		elif c == "@":
			var end := s.find(" ", i)
			state.voice = s.substr(i, end - i)
			i = end
			if not voices.has(state.voice):
				problems.append("%s: there is no voice '%s'" % [where, state.voice])
				state.voice = "lead"
		elif c == "l" or c == "v" or (c == "o" and not drums):
			var n := _number(s, i)
			i += str(n).length()
			if c == "l": state.length = WHOLE / maxi(n, 1)
			elif c == "v": state.vol = n / 15.0
			else: state.octave = n
		else:
			var note := {"at": tick, "midi": 0, "chord": [], "voice": state.voice, "vol": state.vol, "drum": ""}
			var sounds := true
			if c == "r":
				sounds = false
			elif drums and DRUMS.has(c):
				note.drum = c
			elif not drums and STEP_OF.has(c):
				var p := _pitch(s, i - 1, state.octave)
				note.midi = p.x
				i = p.y
			elif not drums and c == "{":
				var octave: int = state.octave
				while i < s.length() and s[i] != "}":
					if s[i] == "<" or s[i] == ">":
						octave += 1 if s[i] == ">" else -1
						i += 1
					elif STEP_OF.has(s[i]):
						var p := _pitch(s, i, octave)
						i = p.y
						if note.chord.is_empty():
							note.midi = p.x
						note.chord.append(p.x - note.midi)
					else:
						problems.append("%s, bar %d: '%s' cannot stand in a chord" % [where, bar + 1, s[i]])
						i += 1
				i += 1
			else:
				problems.append("%s, bar %d: '%s' is not a note here" % [where, bar + 1, c])
				continue
			var held := _length(s, i, state.length)
			i = held.y
			note.len = held.x
			while i < s.length() and s[i] == "^":
				held = _length(s, i + 1, state.length)
				i = held.y
				note.len += held.x
			tick += note.len
			if sounds:
				found.append(note)
	if not patterns.has(name):
		patterns[name] = {}
		pattern_ticks[name] = tick
	patterns[name][channel] = found
	if tick % WHOLE != 0 or tick != pattern_ticks[name]:
		problems.append("%s is %.2f bars long, the pattern has %.2f" % [where, float(tick) / WHOLE, float(pattern_ticks[name]) / WHOLE])
		pattern_ticks[name] = maxi(tick, pattern_ticks[name])


## Writes out [ ... ]4, also inside each other.
func _unroll(text: String, where: String) -> String:
	while true:
		var close := text.find("]")
		var open := text.rfind("[", close) if close >= 0 else text.find("[")
		if open < 0 and close < 0:
			break
		if open < 0 or close < 0:
			problems.append("%s: a [ or ] has no partner" % where)
			return text.replace("[", " ").replace("]", " ") + " "
		var times := _number(text, close + 1)
		text = text.left(open) + (text.substr(open + 1, close - open - 1) + " ").repeat(times) + text.substr(close + 1 + str(times).length())
	return text + " "


func _number(s: String, i: int) -> int:
	var end := i
	while end < s.length() and s[end].is_valid_int():
		end += 1
	if end == i:
		problems.append("a number is missing at '%s'" % s.substr(maxi(0, i - 6), 12))
		return 1
	return int(s.substr(i, end - i))


## Reads a pitch at i -> (midi number, place after it).
func _pitch(s: String, i: int, octave: int) -> Vector2i:
	var midi: int = 12 * (octave + 1) + STEP_OF[s[i]]
	i += 1
	while i < s.length() and (s[i] == "+" or s[i] == "-"):
		midi += 1 if s[i] == "+" else -1
		i += 1
	return Vector2i(midi, i)


## Reads a length at i -> (ticks, place after it).
func _length(s: String, i: int, usual: int) -> Vector2i:
	var ticks := usual
	if i < s.length() and s[i].is_valid_int():
		var n := maxi(_number(s, i), 1)
		if WHOLE % n != 0:
			problems.append("1/%d is not a length this format can count" % n)
		i += str(n).length()
		ticks = WHOLE / n
	var dot := ticks / 2
	while i < s.length() and s[i] == ".":
		ticks += dot
		dot /= 2
		i += 1
	return Vector2i(ticks, i)


func _check() -> void:
	if title == "":
		problems.append("the tune has no title")
	if bpm < 40.0 or bpm > 300.0:
		problems.append("bpm %.0f is not between 40 and 300" % bpm)
	if order.is_empty():
		problems.append("there is no 'play' line")
	for name in order:
		if not patterns.has(name):
			problems.append("'play' asks for pattern %s, which is not there" % name)
